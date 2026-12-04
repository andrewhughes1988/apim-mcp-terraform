variable "resource_group_name" {
  type        = string
  description = "Resource group containing the existing Azure API Management instance."
}

variable "apim_name" {
  type        = string
  description = "Name of the existing Azure API Management instance."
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
  default     = "oauth-prm-discovery"
  description = "APIM resource name for the RFC 9728 PRM discovery API."
}

variable "prm_api_display_name" {
  type        = string
  default     = "OAuth PRM Discovery"
  description = "Display name for the RFC 9728 PRM discovery API in APIM."
}

variable "prm_api_path" {
  type        = string
  default     = ""
  description = "APIM URL suffix for the PRM discovery API. Leave empty for root /.well-known/oauth-protected-resource, or set a path-scoped RFC 9728 path such as .well-known/oauth-protected-resource/<mcp-path> when a root PRM API already exists."

  validation {
    condition     = !startswith(var.prm_api_path, "/") && !endswith(var.prm_api_path, "/")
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
  description = "When true, host an APIM RFC 8414 Authorization Server Metadata shim that advertises code_challenge_methods_supported = [\"S256\"] for Entra ID so strict OAuth 2.1 clients like Antigravity can authenticate. Note: breaks VS Code's automatic login.microsoftonline.com detection."
}
