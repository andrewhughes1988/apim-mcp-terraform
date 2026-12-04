resource "azapi_resource" "mcp_server" {
  type      = "Microsoft.ApiManagement/service/apis@${var.apim_mcp_api_version}"
  name      = var.mcp_server_name
  parent_id = data.azurerm_api_management.existing.id

  body = {
    properties = {
      type                 = "mcp"
      displayName          = var.mcp_server_display_name
      path                 = var.mcp_server_path
      protocols            = ["https"]
      subscriptionRequired = false
    }
  }
}

resource "azapi_resource" "mcp_tools" {
  for_each = local.mcp_tools

  type      = "Microsoft.ApiManagement/service/apis/tools@${var.apim_mcp_api_version}"
  name      = each.key
  parent_id = azapi_resource.mcp_server.id

  body = {
    properties = {
      displayName = each.value.display_name
      description = each.value.description
      operationId = "/apis/${azurerm_api_management_api.inventory.name}/operations/${each.value.operation_id}"
    }
  }

  locks      = [azapi_resource.mcp_server.id]
  depends_on = [azurerm_api_management_api.inventory]
}

resource "azapi_resource" "mcp_policy" {
  type      = "Microsoft.ApiManagement/service/apis/policies@${var.apim_mcp_api_version}"
  name      = "policy"
  parent_id = azapi_resource.mcp_server.id

  body = {
    properties = {
      format = "rawxml"
      value = templatefile("${path.module}/policies/mcp-oauth.xml.tftpl", {
        tenant_id             = local.tenant_id
        authorized_client_ids = [for _, c in local.authorized_clients : c.client_id]
        api_app_id_uri        = local.api_app_id_uri
        api_app_id            = azuread_application.mcp_api.client_id
        scope_name            = var.scope_name
        prm_discovery_url     = local.prm_discovery_url
        scope_uri             = local.scope_uri
      })
    }
  }
}
