# Azure APIM MCP Server with Entra ID OAuth 2.1 (Terraform)

Terraform configuration implementing [apim_mcp_server_with_entra_id_oauth_2_1_setup_guide.md](./apim_mcp_server_with_entra_id_oauth_2_1_setup_guide.md) against an existing Azure API Management instance.

## What It Provisions

- **Microsoft Entra ID (`entra.tf`)**:
  - MCP API app registration (`requested_access_token_version = 2`), Application ID URI, Service Principal, and delegated scope (`MCP.Access`).
  - Custom Public Client app registration with loopback, VS Code, and Antigravity (`https://antigravity.google/oauth-callback`) redirect URIs (`fallback_public_client_enabled = false`).
  - Pre-authorizations on the MCP API for the custom public client, VS Code (`aebc6443-996d-45c2-90f0-388ff96faa56`), and Azure CLI (`04b07795-8ddb-461a-bbee-02f9e1bf7b46`).
- **Mock Inventory REST API (`rest_api.tf`, `openapi/inventory-api.json`)**:
  - Imports an OpenAPI 3.0.3 inventory API under `api_url_suffix` (`inventory`) with `<mock-response>` policies returning example JSON payloads.
- **APIM MCP Server (`mcp.tf`)**:
  - Exposes the 4 REST operations as MCP tools (`Microsoft.ApiManagement/service/apis@2025-09-01-preview` and `.../tools`) at `/<mcp_server_path>/mcp` with `<validate-azure-ad-token>` and `401 WWW-Authenticate` challenge policy.
- **RFC 9728 PRM Discovery (`prm.tf`)**:
  - Unauthenticated root API serving `GET /.well-known/oauth-protected-resource`, or a path-scoped RFC 9728 §3.1 API when `prm_api_path` is set (for sharing an APIM instance that already has a root PRM API).
- **Optional Antigravity Compatibility Shim (`enable_pkce_metadata_shim`, `prm.tf`)**:
  - When `enable_pkce_metadata_shim = true`, APIM hosts an RFC 8414 Authorization Server Metadata endpoint advertising `"code_challenge_methods_supported": ["S256"]` plus `/authorize` and `/token` proxies that strip RFC 8707 `resource=` parameters before forwarding to Microsoft Entra ID.
  - Tradeoff: works with Antigravity and GitHub Copilot CLI, but breaks VS Code's automatic `login.microsoftonline.com` detection.

## Usage

1. Copy `terraform.tfvars.example` to `terraform.tfvars` and set `resource_group_name` and `apim_name` (and optionally `prm_api_path` / `enable_pkce_metadata_shim`).
2. Authenticate with Azure CLI (`az login`) with permissions to manage the APIM instance and Microsoft Entra ID app registrations.
3. Initialize and apply:
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```
4. Print ready-to-paste client configs:
   ```bash
   terraform output -raw copilot_cli_mcp_config
   terraform output -raw vscode_mcp_config
   ```
5. **Google Antigravity** (`~/.gemini/config/mcp_config.json`):
   ```json
   {
     "mcpServers": {
       "apim-test-inventory": {
         "url": "<mcp_server_url>",
         "oauth": {
           "clientId": "<client_app_id>"
         }
       }
     }
   }
   ```
   Open **Customizations > Installed > MCP Servers** in the Antigravity desktop app, click **Authenticate** next to the server, complete the browser sign-in, and paste the authorization code back into Antigravity.

## Verification

1. **PRM Discovery (`200 OK`)**:
   ```bash
   curl -s "$(terraform output -raw prm_discovery_url)"
   ```
2. **Unauthenticated Challenge (`401 Unauthorized` + `WWW-Authenticate`)**:
   ```bash
   curl -i -X POST "$(terraform output -raw mcp_server_url)"
   ```
3. **Authenticated MCP `initialize` via Azure CLI**:
   ```bash
   TOKEN=$(az account get-access-token \
     --tenant "$(terraform output -raw tenant_id)" \
     --scope "$(terraform output -raw scope_uri)" \
     --query accessToken -o tsv)

   curl -i -X POST "$(terraform output -raw mcp_server_url)" \
     -H "Authorization: Bearer $TOKEN" \
     -H "Content-Type: application/json" \
     -H "Accept: application/json, text/event-stream" \
     -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"curl-test","version":"1.0"}}}'
   ```
