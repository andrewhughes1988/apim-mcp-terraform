data "azurerm_client_config" "current" {}

data "azurerm_api_management" "existing" {
  name                = var.apim_name
  resource_group_name = var.resource_group_name
}
