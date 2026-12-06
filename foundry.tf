resource "azurerm_cognitive_account" "foundry" {
  count                      = var.create_foundry ? 1 : 0
  name                       = var.foundry_account_name
  location                   = coalesce(var.foundry_location, var.location)
  resource_group_name        = var.create_resource_group ? azurerm_resource_group.this[0].name : var.resource_group_name
  kind                       = "AIServices"
  sku_name                   = "S0"
  custom_subdomain_name      = var.foundry_account_name
  project_management_enabled = true

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_cognitive_account_project" "foundry" {
  count                = var.create_foundry ? 1 : 0
  name                 = "${var.foundry_account_name}-proj"
  cognitive_account_id = azurerm_cognitive_account.foundry[0].id
  location             = azurerm_cognitive_account.foundry[0].location
  display_name         = "${var.foundry_account_name}-proj"

  identity {
    type = "SystemAssigned"
  }
}

resource "azapi_resource" "haiku" {
  count                     = var.create_foundry ? 1 : 0
  type                      = "Microsoft.CognitiveServices/accounts/deployments@2026-05-01"
  name                      = var.foundry_haiku_deployment_name
  parent_id                 = azurerm_cognitive_account.foundry[0].id
  schema_validation_enabled = false

  body = {
    sku = {
      name     = "GlobalStandard"
      capacity = var.foundry_haiku_capacity
    }
    properties = {
      model = {
        format  = "Anthropic"
        name    = var.foundry_haiku_model_name
        version = var.foundry_haiku_model_version
      }
      modelProviderData = {
        industry         = var.foundry_organization_industry
        organizationName = var.foundry_organization_name
        countryCode      = var.foundry_organization_country_code
      }
    }
  }
}

resource "azurerm_role_assignment" "foundry_user" {
  count                = var.create_foundry ? 1 : 0
  scope                = azurerm_cognitive_account.foundry[0].id
  role_definition_name = "Cognitive Services User"
  principal_id         = data.azurerm_client_config.current.object_id
}
