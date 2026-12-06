# Azure APIM MCP Server with Entra ID OAuth 2.1 (Terraform)

Terraform configuration implementing [apim_mcp_server_with_entra_id_oauth_2_1_setup_guide.md](./apim_mcp_server_with_entra_id_oauth_2_1_setup_guide.md) against an existing Azure API Management instance.

## What It Provisions

- **Microsoft Entra ID (`entra.tf`)**:
  - MCP API app registration (`requested_access_token_version = 2`), Application ID URI, Service Principal, and delegated scope (`MCP.Access`).
  - Custom Public Client app registration with loopback, VS Code, and Antigravity (`https://antigravity.google/oauth-callback`) redirect URIs (`fallback_public_client_enabled = false`).
  - Pre-authorizations on the MCP API for the custom public client, VS Code (`aebc6443-996d-45c2-90f0-388ff96faa56`), and Azure CLI (`04b07795-8ddb-461a-bbee-02f9e1bf7b46`).
- **REST API from OpenAPI (`rest_api.tf`, `locals.tf`)**:
  - Imports any OpenAPI 3.x specification (`openapi_spec_path`, supporting JSON and YAML) under `api_url_suffix`. Defaults to `openapi/inventory-api.json` with `policies/rest-api-mock.xml`, and can be pointed at a real `backend_service_url` (or `servers[0].url` from the spec) with a custom `rest_api_policy_path` (or `null` for pass-through).
- **APIM MCP Server (`mcp.tf`, `locals.tf`)**:
  - Dynamically decodes all operations from the OpenAPI spec's `paths` (with optional `mcp_include_operations` / `mcp_exclude_operations` filters) and exposes them as MCP tools (`Microsoft.ApiManagement/service/apis@2025-09-01-preview` and `.../tools`) at `/<mcp_server_path>/mcp` with `<validate-azure-ad-token>` and `401 WWW-Authenticate` challenge policy.
- **Per-MCP RFC 9728 PRM Discovery (`prm.tf`)**:
  - By default, provisions a path-scoped RFC 9728 §3.1 PRM API per MCP server at `/.well-known/oauth-protected-resource/<mcp_server_path>/mcp` (named `<mcp_server_name>-prm`), allowing multiple MCP servers to coexist on the same APIM instance without path collisions. Set `prm_api_path = ""` to host at root `/.well-known/oauth-protected-resource`.
- **Optional Antigravity Compatibility Shim (`enable_pkce_metadata_shim`, `prm.tf`)**:
  - When `enable_pkce_metadata_shim = true`, APIM hosts an RFC 8414 Authorization Server Metadata endpoint advertising `"code_challenge_methods_supported": ["S256"]` plus `/authorize` and `/token` proxies that strip RFC 8707 `resource=` parameters before forwarding to Microsoft Entra ID.
  - VS Code continues to work via fuzzy `User-Agent` matching in PRM discovery (`direct_entra_user_agent_patterns`, defaulting to `["vscode", "visual studio code", " code/", "code - oss", "code-oss"]`) which returns direct Entra ID (`login.microsoftonline.com`), while Antigravity, Claude Code, and all other non-matching clients default to the APIM PKCE shim.

## Usage

1. Copy `terraform.tfvars.example` to `terraform.tfvars` and set `resource_group_name` and `apim_name` (and optionally `prm_api_path` / `enable_pkce_metadata_shim`).
2. Authenticate with Azure CLI (`az login`) with permissions to manage the APIM instance and Microsoft Entra ID app registrations.
3. Initialize and apply:
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```
4. Print ready-to-paste client configs and decoded MCP tools:
   ```bash
   terraform output -raw copilot_cli_mcp_config
   terraform output -raw vscode_mcp_config
   terraform output -raw antigravity_mcp_config
   terraform output mcp_tools
   ```
5. **Google Antigravity** (`~/.gemini/config/mcp_config.json`):
   Paste the output of `terraform output -raw antigravity_mcp_config`, then open **Customizations > Installed > MCP Servers** in the Antigravity desktop app, click **Authenticate** next to the server, complete the browser sign-in, and paste the authorization code back into Antigravity.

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
