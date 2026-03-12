# =============================================================================
# Hub Module - Hub VNet, Subnets, NSGs
# =============================================================================

variable "location" {}
variable "resource_group_name" {}
variable "prefix" {}
variable "environment" {}
variable "address_space" {}
variable "tags" {}
variable "law_workspace_id" {}

# Subnet CIDRs
locals {
  firewall_subnet      = cidrsubnet(var.address_space, 10, 0)   # /26
  firewall_mgmt_subnet = cidrsubnet(var.address_space, 10, 1)   # /26
  gateway_subnet       = cidrsubnet(var.address_space, 11, 4)   # /27
  bastion_subnet       = cidrsubnet(var.address_space, 11, 5)   # /27
  dns_resolver_subnet  = cidrsubnet(var.address_space, 12, 12)  # /28
  mgmt_subnet          = cidrsubnet(var.address_space, 8, 1)    # /24
}

# Management NSG
resource "azurerm_network_security_group" "mgmt" {
  name                = "${var.prefix}-mgmt-nsg-${var.environment}"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags

  security_rule {
    name                       = "Allow-HTTPS-Inbound"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "VirtualNetwork"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "Deny-All-Inbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

# Hub VNet
resource "azurerm_virtual_network" "hub" {
  name                = "${var.prefix}-hub-vnet-${var.environment}"
  location            = var.location
  resource_group_name = var.resource_group_name
  address_space       = [var.address_space]
  tags                = var.tags
}

# Subnets
resource "azurerm_subnet" "firewall" {
  name                 = "AzureFirewallSubnet"
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [local.firewall_subnet]
}

resource "azurerm_subnet" "firewall_mgmt" {
  name                 = "AzureFirewallManagementSubnet"
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [local.firewall_mgmt_subnet]
}

resource "azurerm_subnet" "gateway" {
  name                 = "GatewaySubnet"
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [local.gateway_subnet]
}

resource "azurerm_subnet" "bastion" {
  name                 = "AzureBastionSubnet"
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [local.bastion_subnet]
}

resource "azurerm_subnet" "dns_resolver" {
  name                 = "dns-inbound-subnet"
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [local.dns_resolver_subnet]

  delegation {
    name = "dns-resolver"
    service_delegation {
      name    = "Microsoft.Network/dnsResolvers"
      actions = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
    }
  }
}

resource "azurerm_subnet" "mgmt" {
  name                 = "management-subnet"
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [local.mgmt_subnet]
}

resource "azurerm_subnet_network_security_group_association" "mgmt" {
  subnet_id                 = azurerm_subnet.mgmt.id
  network_security_group_id = azurerm_network_security_group.mgmt.id
}

# Diagnostics
resource "azurerm_monitor_diagnostic_setting" "hub_vnet" {
  name                       = "diag-hub-vnet"
  target_resource_id         = azurerm_virtual_network.hub.id
  log_analytics_workspace_id = var.law_workspace_id

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# Outputs
output "hub_vnet_id" { value = azurerm_virtual_network.hub.id }
output "hub_vnet_name" { value = azurerm_virtual_network.hub.name }
output "firewall_subnet_id" { value = azurerm_subnet.firewall.id }
output "firewall_mgmt_subnet_id" { value = azurerm_subnet.firewall_mgmt.id }
output "gateway_subnet_id" { value = azurerm_subnet.gateway.id }
output "bastion_subnet_id" { value = azurerm_subnet.bastion.id }
output "dns_resolver_subnet_id" { value = azurerm_subnet.dns_resolver.id }
