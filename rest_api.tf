moved {
  from = azurerm_api_management_api.inventory
  to   = azurerm_api_management_api.rest_api
}

resource "azurerm_api_management_api" "rest_api" {
  name                  = var.rest_api_name
  resource_group_name   = data.azurerm_api_management.existing.resource_group_name
  api_management_name   = data.azurerm_api_management.existing.name
  revision              = "1"
  display_name          = var.rest_api_display_name
  path                  = var.api_url_suffix
  service_url           = local.backend_service_url
  protocols             = ["https"]
  subscription_required = false

  import {
    content_format = local.openapi_content_format
    content_value  = local.openapi_raw
  }
}

moved {
  from = azurerm_api_management_api_policy.inventory_mock
  to   = azurerm_api_management_api_policy.rest_api[0]
}

resource "azurerm_api_management_api_policy" "rest_api" {
  count = local.rest_api_policy_full_path != null ? 1 : 0

  api_name            = azurerm_api_management_api.rest_api.name
  api_management_name = data.azurerm_api_management.existing.name
  resource_group_name = data.azurerm_api_management.existing.resource_group_name

  xml_content = file(local.rest_api_policy_full_path)
}
