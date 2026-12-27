resource "azurerm_log_analytics_workspace" "lab" {
  name                = "log-posture-${random_string.sufixo.result}"
  resource_group_name = azurerm_resource_group.lab.name
  location            = azurerm_resource_group.lab.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  daily_quota_gb      = 0.5
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "activity" {
  name                       = "activity-para-log-analytics"
  target_resource_id         = "/subscriptions/${var.subscription_id}"
  log_analytics_workspace_id = azurerm_log_analytics_workspace.lab.id

  enabled_log { category = "Administrative" }
  enabled_log { category = "Security" }
  enabled_log { category = "Policy" }
}

resource "azurerm_monitor_action_group" "email" {
  name                = "ag-posture"
  resource_group_name = azurerm_resource_group.lab.name
  short_name          = "posture"
  email_receiver {
    name          = "dono"
    email_address = var.email_alerta
  }
}

resource "azurerm_monitor_activity_log_alert" "mudanca" {
  for_each = {
    nsg     = "Microsoft.Network/networkSecurityGroups/write"
    regra   = "Microsoft.Network/networkSecurityGroups/securityRules/write"
    storage = "Microsoft.Storage/storageAccounts/write"
  }
  name                = "alerta-mudanca-${each.key}"
  resource_group_name = azurerm_resource_group.lab.name
  location            = "global"
  scopes              = [azurerm_resource_group.lab.id]

  criteria {
    category       = "Administrative"
    operation_name = each.value
  }
  action {
    action_group_id = azurerm_monitor_action_group.email.id
  }
}

resource "azurerm_consumption_budget_subscription" "lab" {
  name            = "orcamento-lab"
  subscription_id = "/subscriptions/${var.subscription_id}"
  amount          = 50
  time_grain      = "Monthly"
  time_period {
    start_date = "2026-12-01T00:00:00Z"
  }
  notification {
    operator       = "GreaterThan"
    threshold      = 50
    contact_emails = [var.email_alerta]
  }
}
