locals {
  tenant_id = data.azurerm_client_config.current.tenant_id
  apim_host = trimsuffix(trimprefix(data.azurerm_api_management.existing.gateway_url, "https://"), "/")

  api_app_id_uri             = coalesce(var.api_app_id_uri, "api://${azuread_application.mcp_api.client_id}")
  scope_uri                  = "${local.api_app_id_uri}/${var.scope_name}"
  mcp_server_url             = "https://${local.apim_host}/${var.mcp_server_path}/mcp"
  prm_operation_url_template = var.prm_api_path == "" ? "/.well-known/oauth-protected-resource" : "/"
  prm_discovery_url          = var.prm_api_path == "" ? "https://${local.apim_host}/.well-known/oauth-protected-resource" : "https://${local.apim_host}/${var.prm_api_path}/mcp"
  auth_server_path           = "${var.mcp_server_path}-auth"
  authorization_server_url   = var.enable_pkce_metadata_shim ? "https://${local.apim_host}/${local.auth_server_path}" : "https://login.microsoftonline.com/${local.tenant_id}/v2.0"

  public_client_redirect_uris = [
    "http://localhost/callback",
    "http://localhost",
    "http://127.0.0.1",
    "http://127.0.0.1/",
    "https://vscode.dev/redirect",
    "https://antigravity.google/oauth-callback",
  ]

  authorized_clients = {
    custom_public_client = {
      client_id = azuread_application.mcp_client.client_id
    }
    vscode = {
      client_id = "aebc6443-996d-45c2-90f0-388ff96faa56"
    }
    azure_cli = {
      client_id = "04b07795-8ddb-461a-bbee-02f9e1bf7b46"
    }
  }

  mcp_tools = {
    list-inventory-items = {
      operation_id = "listInventoryItems"
      display_name = "list_inventory_items"
      description  = "List inventory items with optional category and stock filters."
    }
    get-inventory-item = {
      operation_id = "getInventoryItem"
      display_name = "get_inventory_item"
      description  = "Get detailed inventory information for a single item by ID."
    }
    create-inventory-item = {
      operation_id = "createInventoryItem"
      display_name = "create_inventory_item"
      description  = "Create a new inventory item record."
    }
    adjust-inventory-stock = {
      operation_id = "adjustInventoryStock"
      display_name = "adjust_inventory_stock"
      description  = "Adjust the on-hand stock quantity for an inventory item."
    }
  }
}
