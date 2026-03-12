# =============================================================================
# Private DNS Module - Zones, VNet Links, DNS Private Resolver
# =============================================================================

variable "location" {}
variable "resource_group_name" {}
variable "prefix" {}
variable "environment" {}
variable "hub_vnet_id" {}
variable "spoke1_vnet_id" {}
variable "spoke2_vnet_id" {}
variable "dns_resolver_subnet_id" {}
variable "tags" {}

locals {
  dns_zones = [
    "contoso.internal",
    "azure.internal",
    "privatelink.blob.core.windows.net",
    "privatelink.database.windows.net",
    "privatelink.vaultcore.azure.net"
  ]

  vnet_links = {
    hub    = var.hub_vnet_id
    spoke1 = var.spoke1_vnet_id
    spoke2 = var.spoke2_vnet_id
  }
}

resource "azurerm_private_dns_zone" "zones" {
  for_each            = toset(local.dns_zones)
  name                = each.value
  resource_group_name = var.resource_group_name
  tags                = var.tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "links" {
  for_each = { for item in flatten([
    for zone in local.dns_zones : [
      for vnet_name, vnet_id in local.vnet_links : {
        key       = "${zone}-${vnet_name}"
        zone      = zone
        vnet_name = vnet_name
        vnet_id   = vnet_id
      }
    ]
  ]) : item.key => item }

  name                  = "${each.value.vnet_name}-link"
  resource_group_name   = var.resource_group_name
  private_dns_zone_name = each.value.zone
  virtual_network_id    = each.value.vnet_id
  registration_enabled  = each.value.zone == "contoso.internal"
  tags                  = var.tags

  depends_on = [azurerm_private_dns_zone.zones]
}

resource "azurerm_private_dns_resolver" "main" {
  name                = "${var.prefix}-dns-resolver-${var.environment}"
  resource_group_name = var.resource_group_name
  location            = var.location
  virtual_network_id  = var.hub_vnet_id
  tags                = var.tags
}

resource "azurerm_private_dns_resolver_inbound_endpoint" "main" {
  name                    = "inbound-endpoint"
  private_dns_resolver_id = azurerm_private_dns_resolver.main.id
  location                = var.location
  tags                    = var.tags

  ip_configurations {
    private_ip_allocation_method = "Dynamic"
    subnet_id                    = var.dns_resolver_subnet_id
  }
}

# Sample DNS Records
resource "azurerm_private_dns_a_record" "jumpbox" {
  name                = "jumpbox"
  zone_name           = "contoso.internal"
  resource_group_name = var.resource_group_name
  ttl                 = 300
  records             = ["10.0.1.4"]

  depends_on = [azurerm_private_dns_zone.zones]
}

output "dns_resolver_id" { value = azurerm_private_dns_resolver.main.id }
output "dns_resolver_inbound_ip" {
  value = azurerm_private_dns_resolver_inbound_endpoint.main.ip_configurations[0].private_ip_address
}
