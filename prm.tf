resource "azurerm_api_management_api" "prm" {
  name                  = local.prm_api_name
  resource_group_name   = data.azurerm_api_management.existing.resource_group_name
  api_management_name   = data.azurerm_api_management.existing.name
  revision              = "1"
  display_name          = local.prm_api_display_name
  path                  = local.prm_api_path
  protocols             = ["https"]
  subscription_required = false

  depends_on = [azurerm_api_management_api.rest_api]
}

resource "azurerm_api_management_api_operation" "prm_get" {
  operation_id        = "get-oauth-protected-resource"
  api_name            = azurerm_api_management_api.prm.name
  api_management_name = data.azurerm_api_management.existing.name
  resource_group_name = data.azurerm_api_management.existing.resource_group_name
  display_name        = "Get OAuth Protected Resource Metadata"
  method              = "GET"
  url_template        = local.prm_operation_url_template

  response {
    status_code = 200
  }
}

resource "azurerm_api_management_api_operation" "prm_get_mcp" {
  count = local.prm_api_path != "" ? 1 : 0

  operation_id        = "get-oauth-protected-resource-mcp"
  api_name            = azurerm_api_management_api.prm.name
  api_management_name = data.azurerm_api_management.existing.name
  resource_group_name = data.azurerm_api_management.existing.resource_group_name
  display_name        = "Get OAuth Protected Resource Metadata (MCP Path)"
  method              = "GET"
  url_template        = "/mcp"

  response {
    status_code = 200
  }
}

resource "azurerm_api_management_api_policy" "prm" {
  api_name            = azurerm_api_management_api.prm.name
  api_management_name = data.azurerm_api_management.existing.name
  resource_group_name = data.azurerm_api_management.existing.resource_group_name

  xml_content = templatefile("${path.module}/policies/prm-discovery.xml.tftpl", {
    mcp_server_url           = local.mcp_server_url
    authorization_server_url = local.authorization_server_url
    scope_uri                = local.scope_uri
  })
}

resource "azurerm_api_management_api" "as_rfc8414" {
  count = var.enable_pkce_metadata_shim ? 1 : 0

  name                  = "${local.prm_api_name}-as-rfc8414"
  resource_group_name   = data.azurerm_api_management.existing.resource_group_name
  api_management_name   = data.azurerm_api_management.existing.name
  revision              = "1"
  display_name          = "${local.prm_api_display_name} AS Metadata (RFC 8414)"
  path                  = ".well-known/oauth-authorization-server/${local.auth_server_path}"
  protocols             = ["https"]
  subscription_required = false

  depends_on = [azurerm_api_management_api.rest_api]
}

resource "azurerm_api_management_api_operation" "as_rfc8414_get" {
  count = var.enable_pkce_metadata_shim ? 1 : 0

  operation_id        = "get-as-metadata-rfc8414"
  api_name            = azurerm_api_management_api.as_rfc8414[0].name
  api_management_name = data.azurerm_api_management.existing.name
  resource_group_name = data.azurerm_api_management.existing.resource_group_name
  display_name        = "Get Authorization Server Metadata (RFC 8414)"
  method              = "GET"
  url_template        = "/"

  response {
    status_code = 200
  }
}

resource "azurerm_api_management_api_policy" "as_rfc8414" {
  count = var.enable_pkce_metadata_shim ? 1 : 0

  api_name            = azurerm_api_management_api.as_rfc8414[0].name
  api_management_name = data.azurerm_api_management.existing.name
  resource_group_name = data.azurerm_api_management.existing.resource_group_name

  xml_content = templatefile("${path.module}/policies/as-metadata.xml.tftpl", {
    authorization_server_url = local.authorization_server_url
    tenant_id                = local.tenant_id
    scope_uri                = local.scope_uri
  })
}

resource "azurerm_api_management_api" "as_path" {
  count = var.enable_pkce_metadata_shim ? 1 : 0

  name                  = "${local.prm_api_name}-as-path"
  resource_group_name   = data.azurerm_api_management.existing.resource_group_name
  api_management_name   = data.azurerm_api_management.existing.name
  revision              = "1"
  display_name          = "${local.prm_api_display_name} AS Metadata (Path)"
  path                  = local.auth_server_path
  protocols             = ["https"]
  subscription_required = false

  depends_on = [azurerm_api_management_api.rest_api]
}

resource "azurerm_api_management_api_operation" "as_path_oauth" {
  count = var.enable_pkce_metadata_shim ? 1 : 0

  operation_id        = "get-as-metadata-oauth"
  api_name            = azurerm_api_management_api.as_path[0].name
  api_management_name = data.azurerm_api_management.existing.name
  resource_group_name = data.azurerm_api_management.existing.resource_group_name
  display_name        = "Get Authorization Server Metadata"
  method              = "GET"
  url_template        = "/.well-known/oauth-authorization-server"

  response {
    status_code = 200
  }
}

resource "azurerm_api_management_api_operation" "as_path_oidc" {
  count = var.enable_pkce_metadata_shim ? 1 : 0

  operation_id        = "get-as-metadata-oidc"
  api_name            = azurerm_api_management_api.as_path[0].name
  api_management_name = data.azurerm_api_management.existing.name
  resource_group_name = data.azurerm_api_management.existing.resource_group_name
  display_name        = "Get OpenID Configuration"
  method              = "GET"
  url_template        = "/.well-known/openid-configuration"

  response {
    status_code = 200
  }
}

resource "azurerm_api_management_api_policy" "as_path" {
  count = var.enable_pkce_metadata_shim ? 1 : 0

  api_name            = azurerm_api_management_api.as_path[0].name
  api_management_name = data.azurerm_api_management.existing.name
  resource_group_name = data.azurerm_api_management.existing.resource_group_name

  xml_content = templatefile("${path.module}/policies/as-metadata.xml.tftpl", {
    authorization_server_url = local.authorization_server_url
    tenant_id                = local.tenant_id
    scope_uri                = local.scope_uri
  })
}

resource "azurerm_api_management_api_operation" "as_path_authorize" {
  count = var.enable_pkce_metadata_shim ? 1 : 0

  operation_id        = "oauth-authorize"
  api_name            = azurerm_api_management_api.as_path[0].name
  api_management_name = data.azurerm_api_management.existing.name
  resource_group_name = data.azurerm_api_management.existing.resource_group_name
  display_name        = "OAuth Authorize Proxy"
  method              = "GET"
  url_template        = "/authorize"

  response {
    status_code = 302
  }
}

resource "azurerm_api_management_api_operation_policy" "as_path_authorize" {
  count = var.enable_pkce_metadata_shim ? 1 : 0

  api_name            = azurerm_api_management_api.as_path[0].name
  api_management_name = data.azurerm_api_management.existing.name
  resource_group_name = data.azurerm_api_management.existing.resource_group_name
  operation_id        = azurerm_api_management_api_operation.as_path_authorize[0].operation_id

  xml_content = templatefile("${path.module}/policies/as-authorize.xml.tftpl", {
    tenant_id = local.tenant_id
  })
}

resource "azurerm_api_management_api_operation" "as_path_token" {
  count = var.enable_pkce_metadata_shim ? 1 : 0

  operation_id        = "oauth-token"
  api_name            = azurerm_api_management_api.as_path[0].name
  api_management_name = data.azurerm_api_management.existing.name
  resource_group_name = data.azurerm_api_management.existing.resource_group_name
  display_name        = "OAuth Token Proxy"
  method              = "POST"
  url_template        = "/token"

  response {
    status_code = 200
  }
}

resource "azurerm_api_management_api_operation_policy" "as_path_token" {
  count = var.enable_pkce_metadata_shim ? 1 : 0

  api_name            = azurerm_api_management_api.as_path[0].name
  api_management_name = data.azurerm_api_management.existing.name
  resource_group_name = data.azurerm_api_management.existing.resource_group_name
  operation_id        = azurerm_api_management_api_operation.as_path_token[0].operation_id

  xml_content = templatefile("${path.module}/policies/as-token.xml.tftpl", {
    tenant_id = local.tenant_id
  })
}
