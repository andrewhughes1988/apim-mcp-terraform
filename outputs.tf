output "tenant_id" {
  value       = local.tenant_id
  description = "Microsoft Entra ID Tenant (Directory) GUID."
}

output "apim_host" {
  value       = local.apim_host
  description = "APIM gateway hostname without scheme."
}

output "api_app_id" {
  value       = azuread_application.mcp_api.client_id
  description = "Application (client) ID GUID of the MCP API app registration."
}

output "api_app_id_uri" {
  value       = local.api_app_id_uri
  description = "Application ID URI of the MCP API app registration."
}

output "scope_uri" {
  value       = local.scope_uri
  description = "Full delegated OAuth scope URI."
}

output "client_app_id" {
  value       = azuread_application.mcp_client.client_id
  description = "Application (client) ID GUID of the custom public client app registration."
}

output "mcp_server_url" {
  value       = local.mcp_server_url
  description = "HTTPS endpoint URL of the APIM MCP server."
}

output "prm_api_path" {
  value       = local.prm_api_path
  description = "APIM URL suffix for the RFC 9728 PRM discovery API."
}

output "prm_discovery_url" {
  value       = local.prm_discovery_url
  description = "HTTPS URL of the RFC 9728 Protected Resource Metadata discovery endpoint."
}

output "mcp_tools" {
  value       = local.mcp_tools
  description = "MCP tools decoded from the OpenAPI specification."
}

output "copilot_cli_mcp_config" {
  description = "Ready-to-paste JSON configuration for ~/.copilot/mcp-config.json."
  value = jsonencode({
    mcpServers = {
      (var.mcp_server_name) = {
        type              = "http"
        url               = local.mcp_server_url
        oauthClientId     = azuread_application.mcp_client.client_id
        oauthPublicClient = true
        oauthScopes = [
          local.scope_uri,
        ]
      }
    }
  })
}

output "vscode_mcp_config" {
  description = "Ready-to-paste JSON configuration for .vscode/mcp.json."
  value = jsonencode({
    servers = {
      (var.mcp_server_name) = {
        type = "http"
        url  = local.mcp_server_url
      }
    }
  })
}

output "antigravity_mcp_config" {
  description = "Ready-to-paste JSON configuration for ~/.gemini/config/mcp_config.json."
  value = jsonencode({
    mcpServers = {
      (var.mcp_server_name) = {
        url = local.mcp_server_url
        oauth = {
          clientId = azuread_application.mcp_client.client_id
        }
      }
    }
  })
}
