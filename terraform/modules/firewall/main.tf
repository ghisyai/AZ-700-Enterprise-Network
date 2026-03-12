# =============================================================================
# Azure Firewall Premium Module
# =============================================================================

variable "location" {}
variable "resource_group_name" {}
variable "prefix" {}
variable "environment" {}
variable "firewall_subnet_id" {}
variable "mgmt_subnet_id" {}
variable "sku_tier" {}
variable "idps_mode" {}
variable "tags" {}
variable "law_workspace_id" {}

resource "azurerm_public_ip" "fw" {
  name                = "${var.prefix}-fw-pip-${var.environment}"
  location            = var.location
  resource_group_name = var.resource_group_name
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = ["1", "2", "3"]
  tags                = var.tags
}

resource "azurerm_public_ip" "fw_mgmt" {
  name                = "${var.prefix}-fw-mgmt-pip-${var.environment}"
  location            = var.location
  resource_group_name = var.resource_group_name
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = ["1", "2", "3"]
  tags                = var.tags
}

resource "azurerm_firewall_policy" "main" {
  name                = "${var.prefix}-fw-policy-${var.environment}"
  location            = var.location
  resource_group_name = var.resource_group_name
  sku                 = var.sku_tier
  threat_intelligence_mode = "Alert"
  tags                = var.tags

  dns {
    proxy_enabled = true
  }

  intrusion_detection {
    mode = var.idps_mode
  }
}

resource "azurerm_firewall_policy_rule_collection_group" "main" {
  name               = "DefaultRuleCollectionGroup"
  firewall_policy_id = azurerm_firewall_policy.main.id
  priority           = 200

  network_rule_collection {
    name     = "AllowSpokeToSpoke"
    priority = 100
    action   = "Allow"

    rule {
      name                  = "Allow-Spoke1-to-Spoke2"
      protocols             = ["TCP", "UDP"]
      source_addresses      = ["10.1.0.0/16"]
      destination_addresses = ["10.2.0.0/16"]
      destination_ports     = ["*"]
    }

    rule {
      name                  = "Allow-Spoke2-to-Spoke1"
      protocols             = ["TCP", "UDP"]
      source_addresses      = ["10.2.0.0/16"]
      destination_addresses = ["10.1.0.0/16"]
      destination_ports     = ["*"]
    }
  }

  application_rule_collection {
    name     = "AllowInternetAccess"
    priority = 200
    action   = "Allow"

    rule {
      name             = "Allow-WindowsUpdate"
      source_addresses = ["10.0.0.0/8"]

      protocols {
        type = "Https"
        port = 443
      }

      fqdn_tags = ["WindowsUpdate"]
    }
  }
}

resource "azurerm_firewall" "main" {
  name                = "${var.prefix}-fw-${var.environment}"
  location            = var.location
  resource_group_name = var.resource_group_name
  sku_name            = "AZFW_VNet"
  sku_tier            = var.sku_tier
  firewall_policy_id  = azurerm_firewall_policy.main.id
  zones               = ["1", "2", "3"]
  tags                = var.tags

  ip_configuration {
    name                 = "fw-ipconfig"
    subnet_id            = var.firewall_subnet_id
    public_ip_address_id = azurerm_public_ip.fw.id
  }

  management_ip_configuration {
    name                 = "fw-mgmt-ipconfig"
    subnet_id            = var.mgmt_subnet_id
    public_ip_address_id = azurerm_public_ip.fw_mgmt.id
  }
}

resource "azurerm_monitor_diagnostic_setting" "firewall" {
  name                       = "diag-firewall"
  target_resource_id         = azurerm_firewall.main.id
  log_analytics_workspace_id = var.law_workspace_id

  enabled_log { category = "AzureFirewallApplicationRule" }
  enabled_log { category = "AzureFirewallNetworkRule" }
  enabled_log { category = "AzureFirewallDnsProxy" }
  enabled_log { category = "AzureFirewallIDPSSignature" }

  metric { category = "AllMetrics"; enabled = true }
}

output "firewall_id" { value = azurerm_firewall.main.id }
output "firewall_private_ip" { value = azurerm_firewall.main.ip_configuration[0].private_ip_address }
output "firewall_public_ip" { value = azurerm_public_ip.fw.ip_address }
output "firewall_policy_id" { value = azurerm_firewall_policy.main.id }
