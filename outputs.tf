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

output "prm_discovery_url" {
  value       = local.prm_discovery_url
  description = "HTTPS URL of the RFC 9728 Protected Resource Metadata discovery endpoint."
}

output "copilot_cli_mcp_config" {
  description = "Ready-to-paste JSON configuration for ~/.copilot/mcp-config.json."
  value = jsonencode({
    mcpServers = {
      apim-test-inventory = {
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
      apim-test-inventory = {
        type = "http"
        url  = local.mcp_server_url
      }
    }
  })
}
