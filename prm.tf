resource "azurerm_api_management_api" "prm" {
  name                  = local.prm_api_name
  resource_group_name   = local.apim_resource_group_name
  api_management_name   = local.apim_name
  revision              = "1"
  display_name          = local.prm_api_display_name
  path                  = ""
  protocols             = ["https"]
  subscription_required = false

  depends_on = [azurerm_api_management_api.rest_api]
}

resource "azurerm_api_management_api_operation" "prm_get" {
  operation_id        = "get-oauth-protected-resource"
  api_name            = azurerm_api_management_api.prm.name
  api_management_name = local.apim_name
  resource_group_name = local.apim_resource_group_name
  display_name        = "Get OAuth Protected Resource Metadata"
  method              = "GET"
  url_template        = local.prm_api_path == "" ? "/.well-known/oauth-protected-resource" : "/${local.prm_api_path}"

  response {
    status_code = 200
  }
}

resource "azurerm_api_management_api_operation_policy" "prm_get" {
  api_name            = azurerm_api_management_api.prm.name
  api_management_name = local.apim_name
  resource_group_name = local.apim_resource_group_name
  operation_id        = azurerm_api_management_api_operation.prm_get.operation_id

  xml_content = templatefile("${path.module}/policies/prm-discovery.xml.tftpl", {
    mcp_server_url                   = local.mcp_server_url
    authorization_server_url         = local.authorization_server_url
    entra_authorization_server_url   = local.entra_authorization_server_url
    enable_pkce_metadata_shim        = var.enable_pkce_metadata_shim
    direct_entra_user_agent_patterns = var.direct_entra_user_agent_patterns
    scope_uri                        = local.scope_uri
  })
}

resource "azurerm_api_management_api_operation" "prm_get_mcp" {
  count = local.prm_api_path != "" ? 1 : 0

  operation_id        = "get-oauth-protected-resource-mcp"
  api_name            = azurerm_api_management_api.prm.name
  api_management_name = local.apim_name
  resource_group_name = local.apim_resource_group_name
  display_name        = "Get OAuth Protected Resource Metadata (MCP Path)"
  method              = "GET"
  url_template        = "/${local.prm_api_path}/mcp"

  response {
    status_code = 200
  }
}

resource "azurerm_api_management_api_operation_policy" "prm_get_mcp" {
  count = local.prm_api_path != "" ? 1 : 0

  api_name            = azurerm_api_management_api.prm.name
  api_management_name = local.apim_name
  resource_group_name = local.apim_resource_group_name
  operation_id        = azurerm_api_management_api_operation.prm_get_mcp[0].operation_id

  xml_content = templatefile("${path.module}/policies/prm-discovery.xml.tftpl", {
    mcp_server_url                   = local.mcp_server_url
    authorization_server_url         = local.authorization_server_url
    entra_authorization_server_url   = local.entra_authorization_server_url
    enable_pkce_metadata_shim        = var.enable_pkce_metadata_shim
    direct_entra_user_agent_patterns = var.direct_entra_user_agent_patterns
    scope_uri                        = local.scope_uri
  })
}

resource "azurerm_api_management_api_operation" "as_rfc8414_get" {
  count = var.enable_pkce_metadata_shim ? 1 : 0

  operation_id        = "get-as-metadata-rfc8414"
  api_name            = azurerm_api_management_api.prm.name
  api_management_name = local.apim_name
  resource_group_name = local.apim_resource_group_name
  display_name        = "Get Authorization Server Metadata (RFC 8414)"
  method              = "GET"
  url_template        = "/.well-known/oauth-authorization-server/${local.auth_server_path}"

  response {
    status_code = 200
  }
}

resource "azurerm_api_management_api_operation_policy" "as_rfc8414_get" {
  count = var.enable_pkce_metadata_shim ? 1 : 0

  api_name            = azurerm_api_management_api.prm.name
  api_management_name = local.apim_name
  resource_group_name = local.apim_resource_group_name
  operation_id        = azurerm_api_management_api_operation.as_rfc8414_get[0].operation_id

  xml_content = templatefile("${path.module}/policies/as-metadata.xml.tftpl", {
    authorization_server_url = local.authorization_server_url
    tenant_id                = local.tenant_id
    scope_uri                = local.scope_uri
  })
}

resource "azurerm_api_management_api_operation" "as_path_oauth" {
  count = var.enable_pkce_metadata_shim ? 1 : 0

  operation_id        = "get-as-metadata-oauth"
  api_name            = azurerm_api_management_api.prm.name
  api_management_name = local.apim_name
  resource_group_name = local.apim_resource_group_name
  display_name        = "Get Authorization Server Metadata"
  method              = "GET"
  url_template        = "/${local.auth_server_path}/.well-known/oauth-authorization-server"

  response {
    status_code = 200
  }
}

resource "azurerm_api_management_api_operation_policy" "as_path_oauth" {
  count = var.enable_pkce_metadata_shim ? 1 : 0

  api_name            = azurerm_api_management_api.prm.name
  api_management_name = local.apim_name
  resource_group_name = local.apim_resource_group_name
  operation_id        = azurerm_api_management_api_operation.as_path_oauth[0].operation_id

  xml_content = templatefile("${path.module}/policies/as-metadata.xml.tftpl", {
    authorization_server_url = local.authorization_server_url
    tenant_id                = local.tenant_id
    scope_uri                = local.scope_uri
  })
}

resource "azurerm_api_management_api_operation" "as_path_oidc" {
  count = var.enable_pkce_metadata_shim ? 1 : 0

  operation_id        = "get-as-metadata-oidc"
  api_name            = azurerm_api_management_api.prm.name
  api_management_name = local.apim_name
  resource_group_name = local.apim_resource_group_name
  display_name        = "Get OpenID Configuration"
  method              = "GET"
  url_template        = "/${local.auth_server_path}/.well-known/openid-configuration"

  response {
    status_code = 200
  }
}

resource "azurerm_api_management_api_operation_policy" "as_path_oidc" {
  count = var.enable_pkce_metadata_shim ? 1 : 0

  api_name            = azurerm_api_management_api.prm.name
  api_management_name = local.apim_name
  resource_group_name = local.apim_resource_group_name
  operation_id        = azurerm_api_management_api_operation.as_path_oidc[0].operation_id

  xml_content = templatefile("${path.module}/policies/as-metadata.xml.tftpl", {
    authorization_server_url = local.authorization_server_url
    tenant_id                = local.tenant_id
    scope_uri                = local.scope_uri
  })
}

resource "azurerm_api_management_api_operation" "as_path_authorize" {
  count = var.enable_pkce_metadata_shim ? 1 : 0

  operation_id        = "oauth-authorize"
  api_name            = azurerm_api_management_api.prm.name
  api_management_name = local.apim_name
  resource_group_name = local.apim_resource_group_name
  display_name        = "OAuth Authorize Proxy"
  method              = "GET"
  url_template        = "/${local.auth_server_path}/authorize"

  response {
    status_code = 302
  }
}

resource "azurerm_api_management_api_operation_policy" "as_path_authorize" {
  count = var.enable_pkce_metadata_shim ? 1 : 0

  api_name            = azurerm_api_management_api.prm.name
  api_management_name = local.apim_name
  resource_group_name = local.apim_resource_group_name
  operation_id        = azurerm_api_management_api_operation.as_path_authorize[0].operation_id

  xml_content = templatefile("${path.module}/policies/as-authorize.xml.tftpl", {
    tenant_id = local.tenant_id
  })
}

resource "azurerm_api_management_api_operation" "as_path_token" {
  count = var.enable_pkce_metadata_shim ? 1 : 0

  operation_id        = "oauth-token"
  api_name            = azurerm_api_management_api.prm.name
  api_management_name = local.apim_name
  resource_group_name = local.apim_resource_group_name
  display_name        = "OAuth Token Proxy"
  method              = "POST"
  url_template        = "/${local.auth_server_path}/token"

  response {
    status_code = 200
  }
}

resource "azurerm_api_management_api_operation_policy" "as_path_token" {
  count = var.enable_pkce_metadata_shim ? 1 : 0

  api_name            = azurerm_api_management_api.prm.name
  api_management_name = local.apim_name
  resource_group_name = local.apim_resource_group_name
  operation_id        = azurerm_api_management_api_operation.as_path_token[0].operation_id

  xml_content = templatefile("${path.module}/policies/as-token.xml.tftpl", {
    tenant_id = local.tenant_id
  })
}

resource "azurerm_api_management_api_operation" "as_path_register" {
  count = var.enable_pkce_metadata_shim ? 1 : 0

  operation_id        = "oauth-register"
  api_name            = azurerm_api_management_api.prm.name
  api_management_name = local.apim_name
  resource_group_name = local.apim_resource_group_name
  display_name        = "OAuth Dynamic Client Registration Shim"
  method              = "POST"
  url_template        = "/${local.auth_server_path}/register"

  response {
    status_code = 201
  }
}

resource "azurerm_api_management_api_operation_policy" "as_path_register" {
  count = var.enable_pkce_metadata_shim ? 1 : 0

  api_name            = azurerm_api_management_api.prm.name
  api_management_name = local.apim_name
  resource_group_name = local.apim_resource_group_name
  operation_id        = azurerm_api_management_api_operation.as_path_register[0].operation_id

  xml_content = templatefile("${path.module}/policies/as-register.xml.tftpl", {
    client_app_id = azuread_application.mcp_client.client_id
  })
}
