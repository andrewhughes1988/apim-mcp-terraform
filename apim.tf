data "azurerm_client_config" "current" {}

resource "azurerm_resource_group" "this" {
  count    = var.create_resource_group ? 1 : 0
  name     = var.resource_group_name
  location = var.location
}

data "azurerm_api_management" "existing" {
  count               = var.create_apim ? 0 : 1
  name                = var.apim_name
  resource_group_name = var.resource_group_name
}

resource "azurerm_api_management" "this" {
  count               = var.create_apim ? 1 : 0
  name                = var.apim_name
  location            = var.location
  resource_group_name = var.create_resource_group ? azurerm_resource_group.this[0].name : var.resource_group_name
  publisher_name      = var.apim_publisher_name
  publisher_email     = var.apim_publisher_email
  sku_name            = var.apim_sku_name
}
