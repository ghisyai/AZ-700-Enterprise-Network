# =============================================================================
# Spoke Module (Reusable) - VNet, Subnets, NSGs, UDR, Peering
# =============================================================================

variable "location" {}
variable "resource_group_name" {}
variable "prefix" {}
variable "environment" {}
variable "spoke_name" {}
variable "address_space" {}
variable "app_subnet_prefix" {}
variable "db_subnet_prefix" {}
variable "hub_vnet_id" {}
variable "hub_vnet_name" {}
variable "firewall_private_ip" {}
variable "tags" {}

# App NSG
resource "azurerm_network_security_group" "app" {
  name                = "${var.prefix}-${var.spoke_name}-app-nsg-${var.environment}"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags

  security_rule {
    name = "Allow-HTTPS"; priority = 100; direction = "Inbound"; access = "Allow"
    protocol = "Tcp"; source_port_range = "*"; destination_port_range = "443"
    source_address_prefix = "VirtualNetwork"; destination_address_prefix = "*"
  }

  security_rule {
    name = "Deny-All"; priority = 4096; direction = "Inbound"; access = "Deny"
    protocol = "*"; source_port_range = "*"; destination_port_range = "*"
    source_address_prefix = "*"; destination_address_prefix = "*"
  }
}

# DB NSG
resource "azurerm_network_security_group" "db" {
  name                = "${var.prefix}-${var.spoke_name}-db-nsg-${var.environment}"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags

  security_rule {
    name = "Allow-SQL-FromApp"; priority = 100; direction = "Inbound"; access = "Allow"
    protocol = "Tcp"; source_port_range = "*"; destination_port_range = "1433"
    source_address_prefix = var.app_subnet_prefix; destination_address_prefix = "*"
  }

  security_rule {
    name = "Deny-All"; priority = 4096; direction = "Inbound"; access = "Deny"
    protocol = "*"; source_port_range = "*"; destination_port_range = "*"
    source_address_prefix = "*"; destination_address_prefix = "*"
  }
}

# UDR - Force all egress through Azure Firewall
resource "azurerm_route_table" "spoke" {
  name                          = "${var.prefix}-${var.spoke_name}-udr-${var.environment}"
  location                      = var.location
  resource_group_name           = var.resource_group_name
  disable_bgp_route_propagation = true
  tags                          = var.tags

  route {
    name                   = "DefaultRoute-ToFirewall"
    address_prefix         = "0.0.0.0/0"
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = var.firewall_private_ip
  }
}

# Spoke VNet
resource "azurerm_virtual_network" "spoke" {
  name                = "${var.prefix}-${var.spoke_name}-vnet-${var.environment}"
  location            = var.location
  resource_group_name = var.resource_group_name
  address_space       = [var.address_space]
  tags                = var.tags
}

# App Subnet
resource "azurerm_subnet" "app" {
  name                 = "app-subnet"
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.spoke.name
  address_prefixes     = [var.app_subnet_prefix]
}

resource "azurerm_subnet_network_security_group_association" "app" {
  subnet_id                 = azurerm_subnet.app.id
  network_security_group_id = azurerm_network_security_group.app.id
}

resource "azurerm_subnet_route_table_association" "app" {
  subnet_id      = azurerm_subnet.app.id
  route_table_id = azurerm_route_table.spoke.id
}

# DB Subnet
resource "azurerm_subnet" "db" {
  name                 = "db-subnet"
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.spoke.name
  address_prefixes     = [var.db_subnet_prefix]
}

resource "azurerm_subnet_network_security_group_association" "db" {
  subnet_id                 = azurerm_subnet.db.id
  network_security_group_id = azurerm_network_security_group.db.id
}

resource "azurerm_subnet_route_table_association" "db" {
  subnet_id      = azurerm_subnet.db.id
  route_table_id = azurerm_route_table.spoke.id
}

# VNet Peering - Spoke to Hub
resource "azurerm_virtual_network_peering" "spoke_to_hub" {
  name                         = "${var.spoke_name}-to-hub"
  resource_group_name          = var.resource_group_name
  virtual_network_name         = azurerm_virtual_network.spoke.name
  remote_virtual_network_id    = var.hub_vnet_id
  allow_forwarded_traffic      = true
  allow_virtual_network_access = true
  use_remote_gateways          = true
}

# VNet Peering - Hub to Spoke
resource "azurerm_virtual_network_peering" "hub_to_spoke" {
  name                         = "hub-to-${var.spoke_name}"
  resource_group_name          = var.resource_group_name
  virtual_network_name         = var.hub_vnet_name
  remote_virtual_network_id    = azurerm_virtual_network.spoke.id
  allow_forwarded_traffic      = true
  allow_virtual_network_access = true
  allow_gateway_transit        = true
}

output "spoke_vnet_id" { value = azurerm_virtual_network.spoke.id }
output "spoke_vnet_name" { value = azurerm_virtual_network.spoke.name }
output "app_subnet_id" { value = azurerm_subnet.app.id }
output "db_subnet_id" { value = azurerm_subnet.db.id }
