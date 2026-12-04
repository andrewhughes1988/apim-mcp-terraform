# Azure APIM MCP Server with Entra ID OAuth 2.1 (PKCE) Setup Guide

This guide documents the end-to-end process for securing a Model Context Protocol (MCP) server hosted in **Azure API Management (APIM)** using **Microsoft Entra ID interactive OAuth 2.1 (PKCE)** and **RFC 9728 Protected Resource Metadata (PRM)** discovery, verified with **GitHub Copilot CLI** and **VS Code**.

---

## Placeholder Tokens

Replace the following tokens throughout this guide before applying configurations:

| Token | Description | Example |
| :--- | :--- | :--- |
| `$$${TENANT_ID_HERE}` | Microsoft Entra ID Tenant (Directory) GUID | `fdfasdf-1sa0-4492-8633-d3ffsfda` |
| `$$${APIM_HOST_HERE}` | APIM gateway hostname (no `https://`) | `my-apim.azure-api.net` |
| `$$${API_APP_ID_HERE}` | Application (client) ID GUID of the MCP API app registration | `feasdff46-f8se-4238-1236-0e7asdfasa7` |
| `$$${API_APP_ID_URI_HERE}` | Application ID URI of the MCP API app registration | `api://mcp.example.com` |
| `$$${SCOPE_NAME_HERE}` | Delegated scope name exposed by the MCP API | `MCP.Access` |
| `$$${CLIENT_APP_ID_HERE}` | Application (client) ID GUID of your custom Public Client app | `feasdff46-f8se-4238-1236-0e7asdfasa7` |
| `$$${MCP_SERVER_PATH_HERE}` | URL path segment for the MCP server in APIM | `test-inventory-mcp` |
| `$$${API_URL_SUFFIX_HERE}` | Non-empty URL suffix for the underlying REST API | `inventory` |

> **Built-in Microsoft Client IDs (do not change):**
> * **VS Code:** `aebc6443-996d-45c2-90f0-388ff96faa56`
> * **Azure CLI:** `04b07795-8ddb-461a-bbee-02f9e1bf7b46`

---

## Part 1: Microsoft Entra ID App Registrations

### 1.1 Register the MCP API (Resource Server)

1. In the Azure Portal, go to **Microsoft Entra ID → App registrations → + New registration**.
2. Name it (e.g., `apim-mcp-test-api`), select **Accounts in this organizational directory only**, and click **Register**.
3. Copy the **Application (client) ID** (`$$${API_APP_ID_HERE}`) and **Directory (tenant) ID** (`$$${TENANT_ID_HERE}`).
4. **Force v2.0 access tokens:**
   * Open **Manifest** in the left menu.
   * Locate `requestedAccessTokenVersion` (under `api` in the Microsoft Graph manifest format) and set it to `2`.
   * Click **Save**.
5. **Expose the API scope:**
   * Open **Expose an API**.
   * Set the **Application ID URI** to `$$${API_APP_ID_URI_HERE}` (e.g., `api://mcp.example.com` or `api://$$${API_APP_ID_HERE}`).
   * Click **+ Add a scope**:
     * **Scope name:** `$$${SCOPE_NAME_HERE}`
     * **Who can consent:** Admins and users
     * **Admin/User consent display names & descriptions:** Provide descriptive text.
     * **State:** Enabled
   * Click **Add scope**.

---

### 1.2 Register the Custom Public Client (for Desktop/CLI Agents)

1. Go to **Microsoft Entra ID → App registrations → + New registration**.
2. Name it (e.g., `apim-mcp-copilot-client`), select **Accounts in this organizational directory only**, and click **Register**.
3. Copy the **Application (client) ID** (`$$${CLIENT_APP_ID_HERE}`).
4. **Configure Loopback Redirect URIs (Authentication Preview UI + Manifest):**
   * Open **Authentication (Preview)** in the left menu.
   * Click **Add Redirect URI** (this replaces `+ Add a platform` in the Preview UI).
   * Select **Mobile and desktop applications** (*Windows, UWP, Console, IoT & Limited-entry Devices, Classic iOS + Android*).
   * Leave the three Microsoft default checkboxes unchecked, type `http://localhost/callback` into the custom URI box, and click **Configure**.
   * *(Optional check)* Under the **Settings** tab, confirm **Allow public client flows** remains **Disabled** (PKCE does not require it).
   * Open **Manifest** in the left menu. Because the portal UI blocks raw `http://127.0.0.1` entries, update `publicClient.redirectUris` directly in JSON to include all required loopback and VS Code URIs:

```json
"publicClient": {
  "redirectUris": [
    "http://localhost/callback",
    "http://localhost",
    "http://127.0.0.1",
    "http://127.0.0.1/",
    "https://vscode.dev/redirect",
    "https://antigravity.google/oauth-callback"
  ]
}
```

   * *(Optional for Google Antigravity)*: Include `"https://antigravity.google/oauth-callback"` in `redirectUris` (and `"https://antigravity.google.com/oauth/callback"` if using Remote Agents).

   * Click **Save**.

---

### 1.3 Pre-Authorize Client Applications on the API

1. Return to the **MCP API** app registration (`apim-mcp-test-api`) → **Expose an API**.
2. Under **Authorized client applications**, click **+ Add a client application** and authorize each client for `$$${API_APP_ID_URI_HERE}/$$${SCOPE_NAME_HERE}`:
   * Your custom public client: `$$${CLIENT_APP_ID_HERE}`
   * VS Code built-in client: `aebc6443-996d-45c2-90f0-388ff96faa56`
   * *(Optional for CLI testing)* Azure CLI: `04b07795-8ddb-461a-bbee-02f9e1bf7b46`

---

## Part 2: Azure API Management (APIM) Configuration

### 2.1 Configure the Underlying REST API and MCP Server

1. Create or import your backend/mock REST API in APIM (e.g., `Test Inventory API`).
2. **Important — Avoid Root Path Collisions:**
   * Open the REST API's **Settings** tab.
   * Ensure **API URL suffix** is **not empty** (set it to `$$${API_URL_SUFFIX_HERE}`, e.g., `inventory`) and click **Save**.
   * *Why:* APIM will block creating the root OAuth discovery API if another HTTP/HTTPS API already claims the empty root path `''`.
3. Expose the API as an MCP Server under **APIs → MCP servers** with path `/$$${MCP_SERVER_PATH_HERE}/mcp`.

---

### 2.2 Create the Root RFC 9728 PRM Discovery Endpoint

1. Go to **APIs → + Add API → HTTP** (Manually define an HTTP API).
2. Configure the API:
   * **Display name:** `OAuth PRM Discovery`
   * **API URL suffix:** *(leave completely blank)*
   * **URL scheme:** `HTTPS`
   * **Subscription required:** Unchecked (must be publicly readable for unauthenticated discovery)
3. Add a `GET` operation with URL template:
   ```text
   /.well-known/oauth-protected-resource
   ```
4. Under **All operations → Inbound processing (`</>`)**, apply the following policy and click **Save**:

```xml
<policies>
    <inbound>
        <base />
        <return-response>
            <set-status code="200" reason="OK" />
            <set-header name="Content-Type" exists-action="override">
                <value>application/json</value>
            </set-header>
            <set-body>{
  "resource": "https://$$${APIM_HOST_HERE}/$$${MCP_SERVER_PATH_HERE}/mcp",
  "authorization_servers": [
    "https://login.microsoftonline.com/$$${TENANT_ID_HERE}/v2.0"
  ],
  "scopes_supported": [
    "$$${API_APP_ID_URI_HERE}/$$${SCOPE_NAME_HERE}"
  ],
  "bearer_methods_supported": ["header"]
}</set-body>
        </return-response>
    </inbound>
    <backend>
        <base />
    </backend>
    <outbound>
        <base />
    </outbound>
    <on-error>
        <base />
    </on-error>
</policies>
```

---

### 2.3 Apply JWT Validation & OAuth Challenge Policy to the MCP Server

Open **APIs → MCP servers → [Your MCP Server] → Policies** and paste the policy below, then click **Save**.

> **Note on schema order:** Keep `<client-application-ids>` before `<audiences>`, followed by `<required-claims>`. Always include the bare `$$${API_APP_ID_HERE}` GUID in `<audiences>`, as Entra ID v2.0 tokens set `aud` to the API's client ID GUID rather than the `api://` URI.

```xml
<policies>
    <inbound>
        <base />
        <validate-azure-ad-token
            tenant-id="$$${TENANT_ID_HERE}"
            header-name="Authorization"
            failed-validation-httpcode="401"
            failed-validation-error-message="Unauthorized">
            <client-application-ids>
                <!-- Custom GitHub Copilot / Desktop public client app -->
                <application-id>$$${CLIENT_APP_ID_HERE}</application-id>
                <!-- VS Code built-in Microsoft client ID -->
                <application-id>aebc6443-996d-45c2-90f0-388ff96faa56</application-id>
                <!-- Optional: Azure CLI (remove after testing if not needed) -->
                <application-id>04b07795-8ddb-461a-bbee-02f9e1bf7b46</application-id>
            </client-application-ids>
            <audiences>
                <audience>$$${API_APP_ID_URI_HERE}</audience>
                <audience>$$${API_APP_ID_HERE}</audience>
            </audiences>
            <required-claims>
                <claim name="scp" match="any" separator=" ">
                    <value>$$${SCOPE_NAME_HERE}</value>
                </claim>
            </required-claims>
        </validate-azure-ad-token>
    </inbound>
    <backend>
        <base />
    </backend>
    <outbound>
        <base />
    </outbound>
    <on-error>
        <base />
        <choose>
            <when condition="@(context.Response.StatusCode == 401)">
                <return-response>
                    <set-status code="401" reason="Unauthorized" />
                    <set-header name="WWW-Authenticate" exists-action="override">
                        <value>Bearer resource_metadata="https://$$${APIM_HOST_HERE}/.well-known/oauth-protected-resource", scope="$$${API_APP_ID_URI_HERE}/$$${SCOPE_NAME_HERE}"</value>
                    </set-header>
                    <set-header name="Content-Type" exists-action="override">
                        <value>application/json</value>
                    </set-header>
                    <set-body>{"error":"unauthorized"}</set-body>
                </return-response>
            </when>
        </choose>
    </on-error>
</policies>
```

*(Alternative: If you prefer explicit v2.0 OpenID metadata and `azp` claim validation, replace `<validate-azure-ad-token>` with `<validate-jwt>` pointing to `https://login.microsoftonline.com/$$${TENANT_ID_HERE}/v2.0/.well-known/openid-configuration`.)*

---

### 2.4 Optional: Google Antigravity Compatibility (RFC 8414 PKCE Shim & Path-Scoped PRM)

Google Antigravity's OAuth 2.1 client (`mcp_auth.go`) enforces two strict checks that Microsoft Entra ID's default metadata/endpoints fail:

1. **Missing `code_challenge_methods_supported`:** Entra ID's `/.well-known/openid-configuration` omits `code_challenge_methods_supported` even though Entra ID supports `S256` PKCE. Antigravity rejects discovery with `does not implement PKCE`.
2. **RFC 8707 `resource=` rejection:** Antigravity sends `resource=https://$$${APIM_HOST_HERE}/$$${MCP_SERVER_PATH_HERE}/mcp` to both `/authorize` and `/token`. Entra ID v2.0 rejects `resource=` when `scope` uses `api://...` with `AADSTS9010010: The resource parameter provided in the request doesn't match with the requested scopes`.

To support Antigravity (while keeping authentication and token issuance on Entra ID):

1. **Host an RFC 8414 AS Metadata & Proxy API in APIM** (at `/$$${MCP_SERVER_PATH_HERE}-auth`, plus `/.well-known/oauth-authorization-server/$$${MCP_SERVER_PATH_HERE}-auth`):
   * `GET /.well-known/oauth-authorization-server` and `/.well-known/openid-configuration` return Entra ID's `jwks_uri` along with `"code_challenge_methods_supported": ["S256"]`, `"authorization_endpoint": "https://$$${APIM_HOST_HERE}/$$${MCP_SERVER_PATH_HERE}-auth/authorize"`, and `"token_endpoint": "https://$$${APIM_HOST_HERE}/$$${MCP_SERVER_PATH_HERE}-auth/token"`.
   * `GET /authorize` strips the `resource` query parameter and returns `302 Found` to `https://login.microsoftonline.com/$$${TENANT_ID_HERE}/oauth2/v2.0/authorize?...`. *(Important: APIM's `context.Request.Url.Query` values are already percent-encoded; do not call `Uri.EscapeDataString()` on them or `redirect_uri` will be double-encoded.)*
   * `POST /token` strips `resource=...` from the `application/x-www-form-urlencoded` body and forwards the request to `https://login.microsoftonline.com/$$${TENANT_ID_HERE}/oauth2/v2.0/token`.
2. **Point PRM `authorization_servers` to the shim:** Set `"authorization_servers": ["https://$$${APIM_HOST_HERE}/$$${MCP_SERVER_PATH_HERE}-auth"]`.
3. **Path-scoped RFC 9728 §3.1 PRM (if sharing APIM):** If the APIM instance already has a root `""` PRM API, host this server's PRM at `/.well-known/oauth-protected-resource/$$${MCP_SERVER_PATH_HERE}` with a `GET /mcp` operation so `GET /.well-known/oauth-protected-resource/$$${MCP_SERVER_PATH_HERE}/mcp` returns `200 OK`, and match that URL in `WWW-Authenticate`.

> **Client tradeoff:** Enabling the RFC 8414 shim works with **Antigravity** and **GitHub Copilot CLI**, but **breaks VS Code's** automatic Microsoft auth detection (VS Code looks for `https://login.microsoftonline.com/...` in `authorization_servers`). Leave it disabled unless you need Antigravity.

---

## Part 3: Client Configuration

### 3.1 GitHub Copilot CLI / Global MCP Config (`~/.copilot/mcp-config.json`)

```json
{
  "mcpServers": {
    "apim-test-inventory": {
      "type": "http",
      "url": "https://$$${APIM_HOST_HERE}/$$${MCP_SERVER_PATH_HERE}/mcp",
      "oauthClientId": "$$${CLIENT_APP_ID_HERE}",
      "oauthPublicClient": true,
      "oauthScopes": [
        "$$${API_APP_ID_URI_HERE}/$$${SCOPE_NAME_HERE}"
      ]
    }
  }
}
```

### 3.2 VS Code Workspace Config (`.vscode/mcp.json`)

When connecting via VS Code's built-in MCP client, VS Code automatically uses its pre-authorized client ID (`aebc6443-996d-45c2-90f0-388ff96faa56`) and discovers scopes from the `WWW-Authenticate` header:

```json
{
  "servers": {
    "apim-test-inventory": {
      "type": "http",
      "url": "https://$$${APIM_HOST_HERE}/$$${MCP_SERVER_PATH_HERE}/mcp"
    }
  }
}
```

### 3.3 Google Antigravity Config (`~/.gemini/config/mcp_config.json`)

*(Requires Section 2.4's RFC 8414 PKCE + `resource`-stripping shim and `https://antigravity.google/oauth-callback` in `redirectUris`.)*

```json
{
  "mcpServers": {
    "apim-test-inventory": {
      "url": "https://$$${APIM_HOST_HERE}/$$${MCP_SERVER_PATH_HERE}/mcp",
      "oauth": {
        "clientId": "$$${CLIENT_APP_ID_HERE}"
      }
    }
  }
}
```

In the **Antigravity desktop app**, open **Customizations → Installed → MCP Servers**, click **Authenticate** next to the server, sign in via the browser, copy the authorization code from `https://antigravity.google/oauth-callback`, and paste it into Antigravity. *(Note: `agy` CLI `/mcp` currently shows status/restart only; authenticate once in the desktop app.)*

---

## Part 4: Verification & Troubleshooting

### 4.1 Verify PRM Discovery Endpoint

```bash
curl -s https://$$${APIM_HOST_HERE}/.well-known/oauth-protected-resource
```

**Expected:** `200 OK` returning JSON with your real `resource`, `authorization_servers`, and `scopes_supported` values (no leftover placeholders).

### 4.2 Verify Unauthenticated `401` Challenge

```bash
curl -i -X POST https://$$${APIM_HOST_HERE}/$$${MCP_SERVER_PATH_HERE}/mcp
```

**Expected:** `HTTP/1.1 401 Unauthorized` with `WWW-Authenticate: Bearer resource_metadata="https://$$${APIM_HOST_HERE}/.well-known/oauth-protected-resource", scope="$$${API_APP_ID_URI_HERE}/$$${SCOPE_NAME_HERE}"` and body `{"error":"unauthorized"}`.

### 4.3 Verify Token Claims & APIM Validation via Azure CLI (Optional)

*(Requires Azure CLI `04b07795-8ddb-461a-bbee-02f9e1bf7b46` to be pre-authorized on the API app and listed in `<client-application-ids>`.)*

1. **Acquire a token:**
   ```bash
   TOKEN=$(az account get-access-token \
     --tenant $$${TENANT_ID_HERE} \
     --scope $$${API_APP_ID_URI_HERE}/$$${SCOPE_NAME_HERE} \
     --query accessToken -o tsv)
   ```

2. **Decode the JWT locally to verify `ver: "2.0"`, `iss`, `aud`, `azp`, and `scp`:**
   ```bash
   python3 -c 'import sys, json, base64; p = sys.argv[1].split(".")[1]; print(json.dumps(json.loads(base64.urlsafe_b64decode(p + "=" * (-len(p) % 4))), indent=2))' "$TOKEN"
   ```

3. **Test an authenticated MCP `initialize` call directly against APIM:**
   ```bash
   curl -i -X POST https://$$${APIM_HOST_HERE}/$$${MCP_SERVER_PATH_HERE}/mcp \
     -H "Authorization: Bearer $TOKEN" \
     -H "Content-Type: application/json" \
     -H "Accept: application/json, text/event-stream" \
     -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"curl-test","version":"1.0"}}}'
   ```
   **Expected:** `HTTP/1.1 200 OK` with a JSON-RPC `initialize` response from Azure API Management.

### 4.4 Common Gotchas

* **Browser says "Authorization Successful", but Copilot still shows `needs-auth` (`401`):**
  * Double-check that `tenant-id` in APIM is your actual GUID (`$$${TENANT_ID_HERE}`) and not a placeholder.
  * Inspect Copilot CLI logs (`~/.copilot/logs/process-*.log`) for the `WWW-Authenticate` header or `401` errors.
  * Clear stale cached OAuth tokens under `~/.copilot/mcp-oauth-config/*.json` and run `/mcp reload` in Copilot CLI after updating APIM policies.
* **Delegated scopes vs. App Roles:** You do **not** assign delegated scopes (`$$${SCOPE_NAME_HERE}`) to individual users—pre-authorizing the client app under **Expose an API → Authorized client applications** is sufficient. Use **App Roles** if you need to restrict access to specific users or groups.
* **Antigravity shows `Unauthorized` with no `Authenticate` button (`does not implement PKCE` in `language_server.log`):** Entra ID's `openid-configuration` omits `code_challenge_methods_supported`. Enable the Section 2.4 RFC 8414 shim and restart the MCP server.
* **Antigravity callback shows `No authorization code found` (`AADSTS9010010`):** Entra ID rejected the RFC 8707 `resource=` parameter. Ensure `/authorize` and `/token` are proxied through APIM with `resource` stripped (and without double-encoding `context.Request.Url.Query` values).