locals {
  consultas = {
    "Conformidade com o Policy"  = "policyresources | where type =~ 'microsoft.policyinsights/policystates' | where properties.policyAssignmentName =~ 'baseline-postura' | summarize total=count() by estado=tostring(properties.complianceState)"
    "Portas expostas"            = "resources | where type =~ 'microsoft.network/networksecuritygroups' | mv-expand r=properties.securityRules | where r.properties.access == 'Allow' and r.properties.direction == 'Inbound' and r.properties.sourceAddressPrefix in ('*','Internet','0.0.0.0/0') | project nsg=name, regra=tostring(r.name), porta=tostring(r.properties.destinationPortRange)"
    "Storage com acesso publico" = "resources | where type =~ 'microsoft.storage/storageaccounts' | project name, acessoPublico=tostring(properties.allowBlobPublicAccess)"
    "Recomendacoes do Defender"  = "securityresources | where type =~ 'microsoft.security/assessments' | where properties.status.code == 'Unhealthy' | summarize total=count() by severidade=tostring(properties.metadata.severity)"
  }
}

resource "random_uuid" "workbook" {}

resource "azurerm_application_insights_workbook" "postura" {
  name                = random_uuid.workbook.result
  resource_group_name = azurerm_resource_group.lab.name
  location            = azurerm_resource_group.lab.location
  display_name        = "Postura de seguranca"
  tags                = local.tags

  data_json = jsonencode({
    version = "Notebook/1.0"
    items = [for titulo, q in local.consultas : {
      type = 3
      name = titulo
      content = {
        version                 = "KqlItem/1.0"
        title                   = titulo
        query                   = q
        size                    = 1
        queryType               = 1
        resourceType            = "microsoft.resourcegraph/resources"
        crossComponentResources = ["/subscriptions/${var.subscription_id}"]
      }
    }]
  })
}
