resource "azurerm_api_management_api" "inventory" {
  name                  = var.rest_api_name
  resource_group_name   = data.azurerm_api_management.existing.resource_group_name
  api_management_name   = data.azurerm_api_management.existing.name
  revision              = "1"
  display_name          = var.rest_api_display_name
  path                  = var.api_url_suffix
  service_url           = "https://mock.internal.local"
  protocols             = ["https"]
  subscription_required = false

  import {
    content_format = "openapi+json"
    content_value  = file("${path.module}/openapi/inventory-api.json")
  }
}

resource "azurerm_api_management_api_policy" "inventory_mock" {
  api_name            = azurerm_api_management_api.inventory.name
  api_management_name = data.azurerm_api_management.existing.name
  resource_group_name = data.azurerm_api_management.existing.resource_group_name

  xml_content = file("${path.module}/policies/rest-api-mock.xml")
}
