resource "random_uuid" "mcp_scope_id" {}

resource "azuread_application" "mcp_api" {
  display_name     = var.api_app_display_name
  sign_in_audience = "AzureADMyOrg"

  api {
    requested_access_token_version = 2

    oauth2_permission_scope {
      admin_consent_description  = "Allow authorized clients to access the APIM MCP Server on behalf of the signed-in user."
      admin_consent_display_name = "Access APIM MCP Server"
      enabled                    = true
      id                         = random_uuid.mcp_scope_id.result
      type                       = "User"
      user_consent_description   = "Allow this application to access the APIM MCP Server on your behalf."
      user_consent_display_name  = "Access APIM MCP Server"
      value                      = var.scope_name
    }
  }

  lifecycle {
    ignore_changes = [identifier_uris]
  }
}

resource "azuread_application_identifier_uri" "mcp_api" {
  application_id = azuread_application.mcp_api.id
  identifier_uri = local.api_app_id_uri
}

resource "azuread_service_principal" "mcp_api" {
  client_id  = azuread_application.mcp_api.client_id
  depends_on = [azuread_application_identifier_uri.mcp_api]
}

resource "azuread_application" "mcp_client" {
  display_name                   = var.client_app_display_name
  sign_in_audience               = "AzureADMyOrg"
  fallback_public_client_enabled = false

  public_client {
    redirect_uris = local.public_client_redirect_uris
  }
}

resource "azuread_service_principal" "mcp_client" {
  client_id = azuread_application.mcp_client.client_id
}

resource "azuread_application_pre_authorized" "clients" {
  for_each = local.authorized_clients

  application_id       = azuread_application.mcp_api.id
  authorized_client_id = each.value.client_id
  permission_ids       = [random_uuid.mcp_scope_id.result]

  depends_on = [
    azuread_application_identifier_uri.mcp_api,
    azuread_service_principal.mcp_api,
  ]
}
