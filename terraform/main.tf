# =============================================================================
# AZ-700 Enterprise Network - Terraform Root Module
# =============================================================================

locals {
  tags = merge(var.tags, {
    environment = var.environment
  })
}

# =============================================================================
# RESOURCE GROUP
# =============================================================================

resource "azurerm_resource_group" "main" {
  name     = "rg-${var.prefix}-enterprise-${var.environment}"
  location = var.location
  tags     = local.tags
}

# =============================================================================
# LOG ANALYTICS WORKSPACE
# =============================================================================

resource "azurerm_log_analytics_workspace" "main" {
  name                = "${var.prefix}-law-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.tags
}

# =============================================================================
# HUB MODULE
# =============================================================================

module "hub" {
  source              = "./modules/hub"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  prefix              = var.prefix
  environment         = var.environment
  address_space       = var.hub_address_space
  tags                = local.tags
  law_workspace_id    = azurerm_log_analytics_workspace.main.id
}

# =============================================================================
# FIREWALL MODULE
# =============================================================================

module "firewall" {
  source                  = "./modules/firewall"
  location                = azurerm_resource_group.main.location
  resource_group_name     = azurerm_resource_group.main.name
  prefix                  = var.prefix
  environment             = var.environment
  firewall_subnet_id      = module.hub.firewall_subnet_id
  mgmt_subnet_id          = module.hub.firewall_mgmt_subnet_id
  sku_tier                = var.firewall_sku_tier
  idps_mode               = var.firewall_idps_mode
  tags                    = local.tags
  law_workspace_id        = azurerm_log_analytics_workspace.main.id
}

# =============================================================================
# SPOKE MODULES
# =============================================================================

module "spoke1" {
  source                   = "./modules/spoke"
  location                 = azurerm_resource_group.main.location
  resource_group_name      = azurerm_resource_group.main.name
  prefix                   = var.prefix
  environment              = var.environment
  spoke_name               = "spoke1"
  address_space            = var.spoke1_address_space
  app_subnet_prefix        = cidrsubnet(var.spoke1_address_space, 8, 1)
  db_subnet_prefix         = cidrsubnet(var.spoke1_address_space, 8, 2)
  hub_vnet_id              = module.hub.hub_vnet_id
  hub_vnet_name            = module.hub.hub_vnet_name
  firewall_private_ip      = module.firewall.firewall_private_ip
  tags                     = local.tags
}

module "spoke2" {
  source                   = "./modules/spoke"
  location                 = azurerm_resource_group.main.location
  resource_group_name      = azurerm_resource_group.main.name
  prefix                   = var.prefix
  environment              = var.environment
  spoke_name               = "spoke2"
  address_space            = var.spoke2_address_space
  app_subnet_prefix        = cidrsubnet(var.spoke2_address_space, 8, 1)
  db_subnet_prefix         = cidrsubnet(var.spoke2_address_space, 8, 2)
  hub_vnet_id              = module.hub.hub_vnet_id
  hub_vnet_name            = module.hub.hub_vnet_name
  firewall_private_ip      = module.firewall.firewall_private_ip
  tags                     = local.tags
}

# =============================================================================
# VPN GATEWAY MODULE
# =============================================================================

module "vpn" {
  source                = "./modules/vpn"
  location              = azurerm_resource_group.main.location
  resource_group_name   = azurerm_resource_group.main.name
  prefix                = var.prefix
  environment           = var.environment
  gateway_subnet_id     = module.hub.gateway_subnet_id
  on_prem_address_space = var.on_prem_address_space
  on_prem_public_ip     = var.on_prem_public_ip
  vpn_shared_key        = var.vpn_shared_key
  gateway_sku           = var.vpn_gateway_sku
  bgp_asn               = var.vpn_bgp_asn
  on_prem_bgp_asn       = var.on_prem_bgp_asn
  tags                  = local.tags
  law_workspace_id      = azurerm_log_analytics_workspace.main.id
}

# =============================================================================
# DNS MODULE
# =============================================================================

module "dns" {
  source               = "./modules/dns"
  location             = azurerm_resource_group.main.location
  resource_group_name  = azurerm_resource_group.main.name
  prefix               = var.prefix
  environment          = var.environment
  hub_vnet_id          = module.hub.hub_vnet_id
  spoke1_vnet_id       = module.spoke1.spoke_vnet_id
  spoke2_vnet_id       = module.spoke2.spoke_vnet_id
  dns_resolver_subnet_id = module.hub.dns_resolver_subnet_id
  tags                 = local.tags
}
