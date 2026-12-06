variable "resource_group_name" {
  type        = string
  description = "Resource group containing the existing Azure API Management instance."
}

variable "apim_name" {
  type        = string
  description = "Name of the existing Azure API Management instance."
}

variable "create_resource_group" {
  type        = bool
  default     = false
  description = "When true, create the Azure resource group specified by resource_group_name."
}

variable "create_apim" {
  type        = bool
  default     = false
  description = "When true, create the Azure API Management instance instead of looking up an existing one."
}

variable "location" {
  type        = string
  default     = "centralus"
  description = "Azure region used when creating the resource group and/or APIM instance."
}

variable "apim_sku_name" {
  type        = string
  default     = "Developer_1"
  description = "SKU name for the APIM instance when create_apim is true (e.g. Developer_1, BasicV2_1, StandardV2_1)."
}

variable "apim_publisher_name" {
  type        = string
  default     = "netsysprep"
  description = "Publisher name for the APIM instance when create_apim is true."
}

variable "apim_publisher_email" {
  type        = string
  default     = "admin@example.com"
  description = "Publisher email for the APIM instance when create_apim is true."
}

variable "api_app_display_name" {
  type        = string
  default     = "apim-mcp-test-api"
  description = "Display name for the Entra ID MCP API app registration."
}

variable "api_app_id_uri" {
  type        = string
  default     = null
  nullable    = true
  description = "Application ID URI for the MCP API app registration. Defaults to api://<api_client_id> when null."
}

variable "scope_name" {
  type        = string
  default     = "MCP.Access"
  description = "Delegated OAuth scope name exposed by the MCP API app registration."
}

variable "client_app_display_name" {
  type        = string
  default     = "apim-mcp-copilot-client"
  description = "Display name for the Entra ID custom public client app registration."
}

variable "openapi_spec_path" {
  type        = string
  default     = "openapi/inventory-api.json"
  description = "Path to the OpenAPI 3.x specification file (JSON or YAML), relative to the module or absolute."
}

variable "backend_service_url" {
  type        = string
  default     = null
  nullable    = true
  description = "Backend service URL for the underlying REST API. When null, falls back to servers[0].url in the OpenAPI spec."
}

variable "rest_api_policy_path" {
  type        = string
  default     = "policies/rest-api-mock.xml"
  nullable    = true
  description = "Path to an APIM XML policy file for the underlying REST API, relative to the module or absolute. Set to null for pass-through without a custom REST API policy."
}

variable "mcp_include_operations" {
  type        = list(string)
  default     = []
  description = "Optional list of OpenAPI operationIds to expose as MCP tools. When empty, all operations in the spec are exposed."
}

variable "mcp_exclude_operations" {
  type        = list(string)
  default     = []
  description = "Optional list of OpenAPI operationIds to exclude from MCP tools."
}

variable "public_client_redirect_uris" {
  type = list(string)
  default = [
    "http://localhost/callback",
    "http://localhost",
    "http://127.0.0.1/callback",
    "http://127.0.0.1",
    "http://127.0.0.1/",
    "https://vscode.dev/redirect",
    "https://antigravity.google/oauth-callback",
  ]
  description = "Redirect URIs registered on the Entra ID custom public client application."
}

variable "rest_api_name" {
  type        = string
  default     = "test-inventory-api"
  description = "APIM resource name for the underlying OpenAPI REST API."
}

variable "rest_api_display_name" {
  type        = string
  default     = "Test Inventory API"
  description = "Display name for the underlying OpenAPI REST API in APIM."
}

variable "api_url_suffix" {
  type        = string
  default     = "inventory"
  description = "Non-empty URL suffix for the underlying REST API in APIM."

  validation {
    condition     = length(trimspace(var.api_url_suffix)) > 0 && !startswith(var.api_url_suffix, "/") && !endswith(var.api_url_suffix, "/")
    error_message = "api_url_suffix must be non-empty and must not start or end with '/'."
  }
}

variable "mcp_server_name" {
  type        = string
  default     = "test-inventory-mcp"
  description = "APIM resource name for the MCP server API."
}

variable "mcp_server_display_name" {
  type        = string
  default     = "Test Inventory MCP Server"
  description = "Display name for the MCP server API in APIM."
}

variable "mcp_server_path" {
  type        = string
  default     = "test-inventory-mcp"
  description = "URL path segment for the MCP server in APIM (served at /<mcp_server_path>/mcp)."

  validation {
    condition     = length(trimspace(var.mcp_server_path)) > 0 && !startswith(var.mcp_server_path, "/") && !endswith(var.mcp_server_path, "/")
    error_message = "mcp_server_path must be non-empty and must not start or end with '/'."
  }
}

variable "prm_api_name" {
  type        = string
  default     = null
  nullable    = true
  description = "APIM resource name for the RFC 9728 PRM discovery API. Defaults to <mcp_server_name>-prm when null."
}

variable "prm_api_display_name" {
  type        = string
  default     = null
  nullable    = true
  description = "Display name for the RFC 9728 PRM discovery API in APIM. Defaults to '<mcp_server_display_name> OAuth PRM Discovery' when null."
}

variable "prm_api_path" {
  type        = string
  default     = null
  nullable    = true
  description = "APIM URL suffix for the PRM discovery API. Defaults to .well-known/oauth-protected-resource/<mcp_server_path> when null so each MCP server has its own isolated PRM endpoint; set to \"\" to host at root /.well-known/oauth-protected-resource."

  validation {
    condition     = var.prm_api_path == null ? true : (!startswith(var.prm_api_path, "/") && !endswith(var.prm_api_path, "/"))
    error_message = "prm_api_path must not start or end with '/'."
  }
}

variable "apim_mcp_api_version" {
  type        = string
  default     = "2025-09-01-preview"
  description = "ARM API version used for AzAPI APIM MCP server, tool, and policy resources."
}

variable "enable_pkce_metadata_shim" {
  type        = bool
  default     = false
  description = "When true, host an APIM RFC 8414 Authorization Server Metadata shim that advertises code_challenge_methods_supported = [\"S256\"] for Entra ID so strict OAuth 2.1 clients like Antigravity can authenticate. Clients matching direct_entra_user_agent_patterns (VS Code by default) still receive direct Entra ID in PRM discovery while all other clients default to the APIM PKCE shim."
}

variable "direct_entra_user_agent_patterns" {
  type        = list(string)
  default     = ["vscode", "visual studio code", " code/", "code - oss", "code-oss"]
  description = "Case-insensitive User-Agent substrings that receive the direct Entra ID authorization_server URL in PRM discovery when enable_pkce_metadata_shim is true. Non-matching clients default to the APIM PKCE shim. Set to [] to always return the shim."
}

variable "create_foundry" {
  type        = bool
  default     = false
  description = "When true, create an Azure AI Foundry (AIServices) account and Claude Haiku deployment for testing Claude Code in third-party Foundry mode."
}

variable "foundry_account_name" {
  type        = string
  default     = "netsysprep-apim-mcp-foundry"
  description = "Globally unique name (and custom subdomain) for the Azure AI Foundry AIServices account."
}

variable "foundry_location" {
  type        = string
  default     = null
  nullable    = true
  description = "Azure region for the Foundry account. Defaults to var.location when null."
}

variable "foundry_haiku_deployment_name" {
  type        = string
  default     = "claude-haiku-5-5"
  description = "Deployment name for Claude Haiku in Azure AI Foundry."
}

variable "foundry_haiku_model_name" {
  type        = string
  default     = "claude-haiku-5-5"
  description = "Anthropic model name in Azure AI Foundry."
}

variable "foundry_haiku_model_version" {
  type        = string
  default     = "2"
  description = "Anthropic model version in Azure AI Foundry."
}

variable "foundry_haiku_capacity" {
  type        = number
  default     = 10
  description = "GlobalStandard capacity for the Claude Haiku deployment."
}

variable "foundry_organization_industry" {
  type        = string
  default     = "technology"
  description = "Industry sent in modelProviderData for Anthropic deployments in Azure AI Foundry."
}

variable "foundry_organization_name" {
  type        = string
  default     = "netsysprep"
  description = "Organization name sent in modelProviderData for Anthropic deployments in Azure AI Foundry."
}

variable "foundry_organization_country_code" {
  type        = string
  default     = "US"
  description = "ISO-3166 alpha-2 country code sent in modelProviderData for Anthropic deployments in Azure AI Foundry."
}
