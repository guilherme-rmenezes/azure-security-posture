data "azurerm_client_config" "atual" {}

resource "random_string" "sufixo" {
  length  = 6
  upper   = false
  special = false
}

locals {
  inseguro = var.fase == "antes"
  tags     = { projeto = "security-posture", fase = var.fase }
}

resource "azurerm_resource_group" "lab" {
  name     = "rg-security-posture"
  location = var.location
  tags     = local.tags
}

# Falha 1: acesso anonimo ao blob (container vazio)
resource "azurerm_storage_account" "lab" {
  name                            = "stposture${random_string.sufixo.result}"
  resource_group_name             = azurerm_resource_group.lab.name
  location                        = azurerm_resource_group.lab.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = local.inseguro
  tags                            = local.tags
}

resource "azurerm_storage_container" "lab" {
  name                  = "publico"
  storage_account_id    = azurerm_storage_account.lab.id
  container_access_type = local.inseguro ? "blob" : "private"
}

# Falha 2: SSH e RDP abertos (sem nenhuma VM ou sub-rede associada)
resource "azurerm_network_security_group" "lab" {
  name                = "nsg-posture"
  resource_group_name = azurerm_resource_group.lab.name
  location            = azurerm_resource_group.lab.location
  tags                = local.tags

  # Sintaxe de atributo: uma lista vazia remove as regras. Com bloco dynamic vazio o provider mantem as antigas.
  security_rule = [
    for nome, regra in(local.inseguro ? { ssh = ["22", 100], rdp = ["3389", 110] } : {}) : {
      name                                       = "allow-${nome}-internet"
      description                                = ""
      priority                                   = regra[1]
      direction                                  = "Inbound"
      access                                     = "Allow"
      protocol                                   = "Tcp"
      source_port_range                          = "*"
      source_port_ranges                         = []
      destination_port_range                     = regra[0]
      destination_port_ranges                    = []
      source_address_prefix                      = "*"
      source_address_prefixes                    = []
      destination_address_prefix                 = "*"
      destination_address_prefixes               = []
      source_application_security_group_ids      = []
      destination_application_security_group_ids = []
    }
  ]
}

# Falha 3: Key Vault sem protecao contra exclusao definitiva
resource "azurerm_key_vault" "lab" {
  name                       = "kv-posture-${random_string.sufixo.result}"
  resource_group_name        = azurerm_resource_group.lab.name
  location                   = azurerm_resource_group.lab.location
  tenant_id                  = data.azurerm_client_config.atual.tenant_id
  sku_name                   = "standard"
  rbac_authorization_enabled = true
  soft_delete_retention_days = 7
  purge_protection_enabled   = local.inseguro ? null : true
  tags                       = local.tags
}

# Falha 4: identidade com Owner sem precisar (limitado ao resource group)
resource "azurerm_user_assigned_identity" "lab" {
  name                = "id-posture"
  resource_group_name = azurerm_resource_group.lab.name
  location            = azurerm_resource_group.lab.location
  tags                = local.tags
}

resource "azurerm_role_assignment" "lab" {
  scope                = azurerm_resource_group.lab.id
  role_definition_name = local.inseguro ? "Owner" : "Reader"
  principal_id         = azurerm_user_assigned_identity.lab.principal_id
  principal_type       = "ServicePrincipal"
}
