locals {
  tenant_id                = data.azurerm_client_config.current.tenant_id
  apim_id                  = var.create_apim ? azurerm_api_management.this[0].id : data.azurerm_api_management.existing[0].id
  apim_name                = var.create_apim ? azurerm_api_management.this[0].name : data.azurerm_api_management.existing[0].name
  apim_resource_group_name = var.create_apim ? azurerm_api_management.this[0].resource_group_name : data.azurerm_api_management.existing[0].resource_group_name
  apim_gateway_url         = var.create_apim ? azurerm_api_management.this[0].gateway_url : data.azurerm_api_management.existing[0].gateway_url
  apim_host                = trimsuffix(trimprefix(local.apim_gateway_url, "https://"), "/")

  api_app_id_uri                 = coalesce(var.api_app_id_uri, "api://${azuread_application.mcp_api.client_id}")
  scope_uri                      = "${local.api_app_id_uri}/${var.scope_name}"
  mcp_server_url                 = "https://${local.apim_host}/${var.mcp_server_path}/mcp"
  prm_api_name                   = coalesce(var.prm_api_name, "${var.mcp_server_name}-prm")
  prm_api_display_name           = coalesce(var.prm_api_display_name, "${var.mcp_server_display_name} OAuth PRM Discovery")
  prm_api_path                   = var.prm_api_path != null ? var.prm_api_path : ".well-known/oauth-protected-resource/${var.mcp_server_path}"
  prm_operation_url_template     = local.prm_api_path == "" ? "/.well-known/oauth-protected-resource" : "/"
  prm_discovery_url              = local.prm_api_path == "" ? "https://${local.apim_host}/.well-known/oauth-protected-resource" : "https://${local.apim_host}/${local.prm_api_path}/mcp"
  auth_server_path               = "${var.mcp_server_path}-auth"
  entra_authorization_server_url = "https://login.microsoftonline.com/${local.tenant_id}/v2.0"
  authorization_server_url       = var.enable_pkce_metadata_shim ? "https://${local.apim_host}/${local.auth_server_path}" : local.entra_authorization_server_url

  openapi_spec_full_path = startswith(var.openapi_spec_path, "/") ? var.openapi_spec_path : "${path.module}/${var.openapi_spec_path}"
  is_yaml_spec           = endswith(lower(var.openapi_spec_path), ".yaml") || endswith(lower(var.openapi_spec_path), ".yml")
  openapi_content_format = local.is_yaml_spec ? "openapi" : "openapi+json"
  openapi_raw            = file(local.openapi_spec_full_path)
  openapi_spec           = local.is_yaml_spec ? yamldecode(local.openapi_raw) : jsondecode(local.openapi_raw)

  backend_service_url = var.backend_service_url != null ? var.backend_service_url : try(local.openapi_spec.servers[0].url, null)

  rest_api_policy_full_path = (
    var.rest_api_policy_path == null || trimspace(var.rest_api_policy_path) == ""
    ? null
    : (startswith(var.rest_api_policy_path, "/") ? var.rest_api_policy_path : "${path.module}/${var.rest_api_policy_path}")
  )

  public_client_redirect_uris = var.public_client_redirect_uris

  authorized_clients = {
    custom_public_client = {
      client_id = azuread_application.mcp_client.client_id
    }
    vscode = {
      client_id = "aebc6443-996d-45c2-90f0-388ff96faa56"
    }
    azure_cli = {
      client_id = "04b07795-8ddb-461a-bbee-02f9e1bf7b46"
    }
  }

  http_methods = toset(["get", "put", "post", "delete", "options", "head", "patch", "trace"])

  openapi_operations = flatten([
    for path, path_item in try(local.openapi_spec.paths, {}) : [
      for method, op in path_item : {
        path   = path
        method = lower(method)
        operation_id = coalesce(
          try(op.operationId, null),
          "${lower(method)}-${trim(replace(lower(path), "/[^a-z0-9]+/", "-"), "-")}"
        )
        description = coalesce(
          try(op.description, null),
          try(op.summary, null),
          "${upper(method)} ${path}"
        )
      }
      if contains(local.http_methods, lower(method)) && can(keys(op))
    ]
    if can(keys(path_item))
  ])

  filtered_operations = [
    for op in local.openapi_operations : op
    if(length(var.mcp_include_operations) == 0 || contains(var.mcp_include_operations, op.operation_id))
    && !contains(var.mcp_exclude_operations, op.operation_id)
  ]

  mcp_tools = {
    for op in local.filtered_operations :
    trim(replace(lower(replace(op.operation_id, "/([a-z0-9])([A-Z])/", "$1-$2")), "/[^a-z0-9-]+/", "-"), "-") => {
      operation_id = op.operation_id
      display_name = trim(replace(lower(replace(op.operation_id, "/([a-z0-9])([A-Z])/", "$${1}_$${2}")), "/[^a-z0-9_]+/", "_"), "_")
      description  = op.description
    }
  }
}
