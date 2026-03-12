# =============================================================================
# VPN Gateway Module (Active/Active, BGP, Zone-Redundant)
# =============================================================================

variable "location" {}
variable "resource_group_name" {}
variable "prefix" {}
variable "environment" {}
variable "gateway_subnet_id" {}
variable "on_prem_address_space" {}
variable "on_prem_public_ip" {}
variable "vpn_shared_key" { sensitive = true }
variable "gateway_sku" {}
variable "bgp_asn" {}
variable "on_prem_bgp_asn" {}
variable "tags" {}
variable "law_workspace_id" {}

resource "azurerm_public_ip" "gw1" {
  name                = "${var.prefix}-vpngw-pip1-${var.environment}"
  location            = var.location
  resource_group_name = var.resource_group_name
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = ["1", "2", "3"]
  tags                = var.tags
}

resource "azurerm_public_ip" "gw2" {
  name                = "${var.prefix}-vpngw-pip2-${var.environment}"
  location            = var.location
  resource_group_name = var.resource_group_name
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = ["1", "2", "3"]
  tags                = var.tags
}

resource "azurerm_virtual_network_gateway" "vpn" {
  name                = "${var.prefix}-vpngw-${var.environment}"
  location            = var.location
  resource_group_name = var.resource_group_name
  type                = "Vpn"
  vpn_type            = "RouteBased"
  sku                 = var.gateway_sku
  active_active       = true
  enable_bgp          = true
  tags                = var.tags

  bgp_settings {
    asn = var.bgp_asn
  }

  ip_configuration {
    name                          = "vnetGatewayConfig1"
    subnet_id                     = var.gateway_subnet_id
    public_ip_address_id          = azurerm_public_ip.gw1.id
    private_ip_address_allocation = "Dynamic"
  }

  ip_configuration {
    name                          = "vnetGatewayConfig2"
    subnet_id                     = var.gateway_subnet_id
    public_ip_address_id          = azurerm_public_ip.gw2.id
    private_ip_address_allocation = "Dynamic"
  }

  vpn_client_configuration {
    address_space = ["172.16.0.0/24"]
    vpn_client_protocols = ["OpenVPN", "IkeV2"]
  }
}

resource "azurerm_local_network_gateway" "onprem" {
  name                = "${var.prefix}-lng-onprem-${var.environment}"
  location            = var.location
  resource_group_name = var.resource_group_name
  gateway_address     = var.on_prem_public_ip
  address_space       = [var.on_prem_address_space]
  tags                = var.tags

  bgp_settings {
    asn                 = var.on_prem_bgp_asn
    bgp_peering_address = "10.100.0.254"
  }
}

resource "azurerm_virtual_network_gateway_connection" "s2s" {
  name                = "${var.prefix}-vpn-conn-onprem-${var.environment}"
  location            = var.location
  resource_group_name = var.resource_group_name
  type                = "IPsec"
  enable_bgp          = true
  shared_key          = var.vpn_shared_key
  tags                = var.tags

  virtual_network_gateway_id      = azurerm_virtual_network_gateway.vpn.id
  local_network_gateway_id        = azurerm_local_network_gateway.onprem.id

  ipsec_policy {
    ike_encryption   = "AES256"
    ike_integrity    = "SHA256"
    dh_group         = "DHGroup14"
    ipsec_encryption = "AES256"
    ipsec_integrity  = "SHA256"
    pfs_group        = "PFS14"
    sa_lifetime      = 28800
    sa_datasize      = 0
  }
}

resource "azurerm_monitor_diagnostic_setting" "vpn_gw" {
  name                       = "diag-vpngw"
  target_resource_id         = azurerm_virtual_network_gateway.vpn.id
  log_analytics_workspace_id = var.law_workspace_id

  enabled_log { category = "GatewayDiagnosticLog" }
  enabled_log { category = "TunnelDiagnosticLog" }
  enabled_log { category = "RouteDiagnosticLog" }
  enabled_log { category = "IKEDiagnosticLog" }

  metric { category = "AllMetrics"; enabled = true }
}

output "vpn_gateway_id" { value = azurerm_virtual_network_gateway.vpn.id }
output "vpn_gateway_public_ips" {
  value = [azurerm_public_ip.gw1.ip_address, azurerm_public_ip.gw2.ip_address]
}
