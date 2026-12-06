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
  fallback_public_client_enabled = true

  public_client {
    redirect_uris = local.public_client_redirect_uris
  }

  required_resource_access {
    resource_app_id = "7d312290-28c8-473c-a0ed-8e53749b6d6d"

    resource_access {
      id   = "5f1e8914-a52b-429f-9324-91b92b81adaf"
      type = "Scope"
    }
  }

  required_resource_access {
    resource_app_id = "18a66f5f-dbdf-4c17-9dd7-1634712a9cbe"

    resource_access {
      id   = "1a7925b5-f871-417a-9b8b-303f9f29fa10"
      type = "Scope"
    }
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
