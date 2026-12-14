resource "random_password" "password" {
  length           = 32
  special          = true
  override_special = "#%$"
  upper            = true
  lower            = true
  numeric          = true
}

resource "azurerm_mssql_server" "az_mssql_server" {

  depends_on = [
    random_password.password
  ]

  name                         = "${var.name_prefix}-sqlserver"
  resource_group_name          = var.resource_group_name
  location                     = var.location
  version                      = var.db_server.version
  minimum_tls_version          = var.db_server.minimum_tls_version
  administrator_login          = var.db_server.administrator_login
  administrator_login_password = random_password.password.result

  dynamic "azuread_administrator" {
    for_each = var.azuread_administrator != null ? [var.azuread_administrator] : []
    content {
      login_username              = azuread_administrator.value.login_username
      object_id                   = azuread_administrator.value.object_id
      azuread_authentication_only = azuread_administrator.value.azuread_authentication_only
    }
  }

  lifecycle {
    # Azure never returns the password, so a server that was imported (for example after
    # `az resource move`) has none in state, and Terraform would try to set it again. With
    # azuread_authentication_only = true the provider rejects any password change, which fails
    # the plan. The password is still set when the server is created.
    # Known limit: changing random_password no longer rotates the password on an existing server;
    # to rotate it, set it with `az sql server update --admin-password`.
    ignore_changes = [administrator_login_password]
  }
}

resource "azurerm_mssql_database" "az_mssql_database" {

  depends_on = [azurerm_mssql_server.az_mssql_server]

  name                 = "${var.name_prefix}-db"
  server_id            = azurerm_mssql_server.az_mssql_server.id
  collation            = var.database.collation
  max_size_gb          = var.database.max_size_gb
  sku_name             = var.database.sku_name
  zone_redundant       = var.database.zone_redundant
  storage_account_type = var.database.storage_account_type

  tags = var.tags
}
