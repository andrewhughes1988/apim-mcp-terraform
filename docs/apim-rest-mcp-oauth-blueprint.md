# Azure APIM REST MCP Server with Entra ID OAuth 2.1 (PKCE + PRM + DCR Shim)

Portal-agnostic blueprint for securing any OpenAPI-backed REST MCP server on Azure API Management (APIM) with Microsoft Entra ID OAuth 2.1 so VS Code, Claude Desktop, Claude Code CLI, Copilot CLI, and Google Antigravity authenticate with zero per-user client ID setup.

## Placeholders

| Placeholder | Meaning | Example |
| :--- | :--- | :--- |
| `<TENANT_ID>` | Entra ID Tenant GUID | `3b46d1a6-...` |
| `<APIM_HOST>` | APIM gateway host (no scheme) | `my-apim.azure-api.net` |
| `<API_APP_ID>` | MCP API App Registration client ID | `e8b76b59-...` |
| `<API_APP_ID_URI>` | MCP API Application ID URI | `api://mcp.example.com` |
| `<SCOPE_NAME>` | Delegated scope name | `MCP.Auth` |
| `<CLIENT_APP_ID>` | Custom Public Client App ID | `a4eec889-...` |
| `<REST_API_SUFFIX>` | Non-empty APIM suffix for REST API | `inventory` |
| `<MCP_PATH>` | APIM path segment for MCP server | `my-mcp` |
| `<AUTH_PATH>` | APIM path segment for OAuth shim | `<MCP_PATH>-auth` |

---

## 1. Microsoft Entra ID *(Terraform: `entra.tf`, `variables.tf`)*

1. **MCP API App Registration** (`AzureADMyOrg`):
   - Manifest: `api.requestedAccessTokenVersion = 2` (issues v2.0 JWTs).
   - **Expose an API → Application ID URI:** `<API_APP_ID_URI>` (e.g. `api://<API_APP_ID>` or `api://mcp.example.com`).
   - **Add a scope:** `<SCOPE_NAME>` (Type: `User`, Enabled). Full scope URI: `<API_APP_ID_URI>/<SCOPE_NAME>`.
2. **Public Client App Registration** (`AzureADMyOrg`, no client secret):
   - **Authentication → Mobile and desktop applications** redirect URIs:
     - `http://localhost/callback`
     - `http://localhost`
     - `http://127.0.0.1/callback`
     - `http://127.0.0.1`
     - `http://127.0.0.1/`
     - `https://vscode.dev/redirect`
     - `https://antigravity.google/oauth-callback`
   - **Allow public client flows:** `true` (enables device-code fallback if needed; PKCE works with or without it).
3. **Pre-Authorize Clients on the MCP API** (**Expose an API → Authorized client applications**):
   - `<CLIENT_APP_ID>` — **required** for all clients using the `/register` shim.
   - `aebc6443-996d-45c2-90f0-388ff96faa56` — optional (VS Code built-in client).
   - `04b07795-8ddb-461a-bbee-02f9e1bf7b46` — optional (Azure CLI for `curl` testing).

---

## 2. Underlying REST API in APIM *(Terraform: `rest_api.tf`)*

- Import any **OpenAPI 3.x** spec (JSON or YAML).
- **Protocols:** `https` only.
- **Subscription required:** `false` (OAuth bearer validation happens on the MCP server).
- **API URL suffix:** Must be **non-empty** (`<REST_API_SUFFIX>`). Leaving it blank claims root `""` and blocks hosting `.well-known` discovery.

---

## 3. APIM MCP Server *(Terraform: `mcp.tf`, `policies/mcp-oauth.xml.tftpl`)*

- **Resource:** `Microsoft.ApiManagement/service/apis@2025-09-01-preview` with `type = "mcp"`, `path = "<MCP_PATH>"` (served at `https://<APIM_HOST>/<MCP_PATH>/mcp`), `protocols = ["https"]`, `subscriptionRequired = false`.
- **Tools:** Map each OpenAPI `operationId` (`Microsoft.ApiManagement/service/apis/tools@2025-09-01-preview`) to `/apis/<rest_api_name>/operations/<operationId>`.
- **Inbound Policy (`<validate-azure-ad-token>`):** Keep elements in this exact schema order, and include **both** `<API_APP_ID_URI>` and bare `<API_APP_ID>` GUID in `<audiences>` (Entra v2.0 tokens set `aud` to the GUID):

```xml
<inbound>
    <base />
    <validate-azure-ad-token
        tenant-id="<TENANT_ID>"
        header-name="Authorization"
        failed-validation-httpcode="401"
        failed-validation-error-message="Unauthorized">
        <client-application-ids>
            <application-id><CLIENT_APP_ID></application-id>
            <application-id>aebc6443-996d-45c2-90f0-388ff96faa56</application-id>
            <application-id>04b07795-8ddb-461a-bbee-02f9e1bf7b46</application-id>
        </client-application-ids>
        <audiences>
            <audience><API_APP_ID_URI></audience>
            <audience><API_APP_ID></audience>
        </audiences>
        <required-claims>
            <claim name="scp" match="any" separator=" ">
                <value><SCOPE_NAME></value>
            </claim>
        </required-claims>
    </validate-azure-ad-token>
</inbound>
```

- **On-Error Policy (`401` Challenge):** Return `WWW-Authenticate` pointing to the path-scoped PRM endpoint:

```xml
<on-error>
    <base />
    <choose>
        <when condition="@(context.Response.StatusCode == 401)">
            <return-response>
                <set-status code="401" reason="Unauthorized" />
                <set-header name="WWW-Authenticate" exists-action="override">
                    <value>Bearer resource_metadata="https://<APIM_HOST>/.well-known/oauth-protected-resource/<MCP_PATH>/mcp", scope="<API_APP_ID_URI>/<SCOPE_NAME>"</value>
                </set-header>
                <set-header name="Content-Type" exists-action="override">
                    <value>application/json</value>
                </set-header>
                <set-body>{"error":"unauthorized"}</set-body>
            </return-response>
        </when>
    </choose>
</on-error>
```

---

## 4. PRM Discovery & OAuth 2.1 Shim in APIM *(Terraform: `prm.tf`, `policies/prm-discovery.xml.tftpl`, `policies/as-*.xml.tftpl`)*

### Why the shim is required for universal client compatibility
- **Strips RFC 8707 `resource=`:** MCP clients (including VS Code) send `resource=https://<APIM_HOST>/<MCP_PATH>/mcp` alongside `scope=<API_APP_ID_URI>/<SCOPE_NAME>`. Entra ID rejects this mismatch with `AADSTS9010010` unless `resource=` is stripped at `/authorize` and `/token`.
- **Advertises `code_challenge_methods_supported: ["S256"]`:** Entra's OIDC metadata omits this field, causing strict OAuth 2.1 clients (e.g., Antigravity) to abort before login.
- **Static RFC 7591 DCR (`POST /register`):** Entra ID has no Dynamic Client Registration endpoint. Hosting `/register` in APIM returns `<CLIENT_APP_ID>` automatically so zero clients need manual `clientId` configuration.

### Root HTTP API (`path = ""`, `protocols = ["https"]`, `subscription_required = false`)

| # | Method | URL Template | Behavior |
| :--- | :--- | :--- | :--- |
| 1 | `GET` | `/.well-known/oauth-protected-resource/<MCP_PATH>` | Returns PRM JSON (`200 OK`) |
| 2 | `GET` | `/.well-known/oauth-protected-resource/<MCP_PATH>/mcp` | Returns PRM JSON (`200 OK`) |
| 3 | `GET` | `/.well-known/oauth-authorization-server/<AUTH_PATH>` | Returns AS Metadata JSON (`200 OK`) |
| 4 | `GET` | `/<AUTH_PATH>/.well-known/oauth-authorization-server` | Returns AS Metadata JSON (`200 OK`) |
| 5 | `GET` | `/<AUTH_PATH>/.well-known/openid-configuration` | Returns AS Metadata JSON (`200 OK`) |
| 6 | `GET` | `/<AUTH_PATH>/authorize` | `302 Found` to `https://login.microsoftonline.com/<TENANT_ID>/oauth2/v2.0/authorize` with `resource` query param removed |
| 7 | `POST` | `/<AUTH_PATH>/token` | Forwards `POST` to `https://login.microsoftonline.com/<TENANT_ID>/oauth2/v2.0/token` with `resource=` form param removed |
| 8 | `POST` | `/<AUTH_PATH>/register` | Returns `201 Created`, `Cache-Control: no-store`, `client_id: "<CLIENT_APP_ID>"`, `token_endpoint_auth_method: "none"`, echoing `client_name`, `redirect_uris`, `grant_types`, `response_types` |

- **PRM JSON body (Routes 1 & 2):**
  ```json
  {
    "resource": "https://<APIM_HOST>/<MCP_PATH>/mcp",
    "authorization_servers": [
      "https://<APIM_HOST>/<AUTH_PATH>"
    ],
    "scopes_supported": [
      "<API_APP_ID_URI>/<SCOPE_NAME>"
    ],
    "bearer_methods_supported": ["header"]
  }
  ```
- **AS Metadata JSON body (Routes 3–5):**
  ```json
  {
    "issuer": "https://<APIM_HOST>/<AUTH_PATH>",
    "authorization_endpoint": "https://<APIM_HOST>/<AUTH_PATH>/authorize",
    "token_endpoint": "https://<APIM_HOST>/<AUTH_PATH>/token",
    "registration_endpoint": "https://<APIM_HOST>/<AUTH_PATH>/register",
    "jwks_uri": "https://login.microsoftonline.com/<TENANT_ID>/discovery/v2.0/keys",
    "response_types_supported": ["code"],
    "grant_types_supported": ["authorization_code", "refresh_token"],
    "token_endpoint_auth_methods_supported": ["none"],
    "code_challenge_methods_supported": ["S256"],
    "scopes_supported": [
      "<API_APP_ID_URI>/<SCOPE_NAME>",
      "openid",
      "profile",
      "offline_access"
    ]
  }
  ```
- **VS Code routing note:** In `terraform.tfvars`, set `direct_entra_user_agent_patterns = []` so VS Code also receives `https://<APIM_HOST>/<AUTH_PATH>` instead of direct Entra ID (which triggers `AADSTS9010010` on `*.azure-api.net` hosts).
- **Multi-MCP coexistence:** Because APIM only allows one API at root `path = ""`, either place all path-scoped operations (`/.well-known/oauth-protected-resource/<MCP_PATH>/mcp` and `/<MCP_PATH>-auth/*`) inside that single root API or use distinct `<MCP_PATH>` / `<AUTH_PATH>` prefixes per MCP server so they never collide.

---

## 5. Client Configuration Summary

| Client | Minimal Configuration |
| :--- | :--- |
| **VS Code** | `.mcp.json` / `.vscode/mcp.json` with `type: "http"` and `url: "https://<APIM_HOST>/<MCP_PATH>/mcp"` (no `clientId` needed; auto-registers via `/register`) |
| **Claude Desktop** | Connector with URL `https://<APIM_HOST>/<MCP_PATH>/mcp` and **OAuth: Auto-register (dynamic client registration)** |
| **Claude Code CLI** | `claude mcp add --transport http <MCP_PATH> https://<APIM_HOST>/<MCP_PATH>/mcp` (or add `--client-id <CLIENT_APP_ID>`) |
| **Copilot CLI** | `~/.copilot/mcp-config.json` with `type: "http"`, `url`, `oauthClientId: "<CLIENT_APP_ID>"`, `oauthPublicClient: true`, `oauthScopes: ["<API_APP_ID_URI>/<SCOPE_NAME>"]` |
| **Antigravity** | `~/.gemini/config/mcp_config.json` with `url` and `oauth.clientId: "<CLIENT_APP_ID>"` |

---

## 6. Verification

```bash
# 1. Unauthenticated challenge (expect 401 + WWW-Authenticate)
curl -i -X POST "https://<APIM_HOST>/<MCP_PATH>/mcp"

# 2. PRM discovery (expect 200 + authorization_servers pointing to /<AUTH_PATH>)
curl -s "https://<APIM_HOST>/.well-known/oauth-protected-resource/<MCP_PATH>/mcp"

# 3. AS metadata (expect 200 + registration_endpoint + code_challenge_methods_supported: ["S256"])
curl -s "https://<APIM_HOST>/.well-known/oauth-authorization-server/<AUTH_PATH>"

# 4. Static DCR shim (expect 201 Created + client_id)
curl -i -s -X POST "https://<APIM_HOST>/<AUTH_PATH>/register" \
  -H "Content-Type: application/json" \
  -d '{"client_name":"test","redirect_uris":["http://127.0.0.1/callback"],"grant_types":["authorization_code","refresh_token"],"response_types":["code"],"token_endpoint_auth_method":"none"}'
```
