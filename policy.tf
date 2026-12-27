locals {
  efeito  = local.inseguro ? "Audit" : "Deny"
  builtin = "/providers/Microsoft.Authorization/policyDefinitions"
  regras = {
    blob_publico = "${local.builtin}/4fa4b6c0-31ca-4c0d-b10d-24b96f62a751"
    https        = "${local.builtin}/404c3081-a854-4457-ae30-26a93ef643f9"
    kv_purge     = "${local.builtin}/0b60c0b2-2dc2-4e1c-b5c9-abbed971de53"
    portas       = azurerm_policy_definition.portas.id
  }
}

resource "azurerm_policy_definition" "portas" {
  name         = "nsg-sem-gerencia-exposta"
  display_name = "NSG nao pode expor SSH ou RDP para a internet"
  policy_type  = "Custom"
  mode         = "All"

  parameters = jsonencode({
    effect = { type = "String", allowedValues = ["Audit", "Deny", "Disabled"], defaultValue = "Audit" }
  })

  # Cobre o NSG inteiro e tambem a regra criada sozinha (recurso filho securityRules)
  policy_rule = jsonencode({
    if = {
      anyOf = [
        {
          allOf = [
            { field = "type", equals = "Microsoft.Network/networkSecurityGroups" },
            {
              count = {
                field = "Microsoft.Network/networkSecurityGroups/securityRules[*]"
                where = {
                  allOf = [
                    { field = "Microsoft.Network/networkSecurityGroups/securityRules[*].access", equals = "Allow" },
                    { field = "Microsoft.Network/networkSecurityGroups/securityRules[*].direction", equals = "Inbound" },
                    { field = "Microsoft.Network/networkSecurityGroups/securityRules[*].sourceAddressPrefix", in = ["*", "Internet", "0.0.0.0/0"] },
                    { field = "Microsoft.Network/networkSecurityGroups/securityRules[*].destinationPortRange", in = ["22", "3389", "*"] }
                  ]
                }
              }
              greater = 0
            }
          ]
        },
        {
          allOf = [
            { field = "type", equals = "Microsoft.Network/networkSecurityGroups/securityRules" },
            { field = "Microsoft.Network/networkSecurityGroups/securityRules/access", equals = "Allow" },
            { field = "Microsoft.Network/networkSecurityGroups/securityRules/direction", equals = "Inbound" },
            { field = "Microsoft.Network/networkSecurityGroups/securityRules/sourceAddressPrefix", in = ["*", "Internet", "0.0.0.0/0"] },
            { field = "Microsoft.Network/networkSecurityGroups/securityRules/destinationPortRange", in = ["22", "3389", "*"] }
          ]
        }
      ]
    }
    then = { effect = "[parameters('effect')]" }
  })
}

resource "azurerm_policy_set_definition" "baseline" {
  name         = "baseline-postura"
  display_name = "Baseline de postura do laboratorio"
  policy_type  = "Custom"

  parameters = jsonencode({ effect = { type = "String", defaultValue = "Audit" } })

  dynamic "policy_definition_reference" {
    for_each = local.regras
    content {
      reference_id         = policy_definition_reference.key
      policy_definition_id = policy_definition_reference.value
      parameter_values     = jsonencode({ effect = { value = "[parameters('effect')]" } })
    }
  }
}

resource "azurerm_resource_group_policy_assignment" "baseline" {
  name                 = "baseline-postura"
  resource_group_id    = azurerm_resource_group.lab.id
  policy_definition_id = azurerm_policy_set_definition.baseline.id
  parameters           = jsonencode({ effect = { value = local.efeito } })
}
