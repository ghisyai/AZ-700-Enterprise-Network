# =============================================================================
# Outputs
# =============================================================================

output "resource_group_name" {
  description = "Resource Group name"
  value       = azurerm_resource_group.main.name
}

output "hub_vnet_id" {
  description = "Hub VNet resource ID"
  value       = module.hub.hub_vnet_id
}

output "spoke1_vnet_id" {
  description = "Spoke 1 VNet resource ID"
  value       = module.spoke1.spoke_vnet_id
}

output "spoke2_vnet_id" {
  description = "Spoke 2 VNet resource ID"
  value       = module.spoke2.spoke_vnet_id
}

output "firewall_private_ip" {
  description = "Azure Firewall private IP (use as next hop in UDRs)"
  value       = module.firewall.firewall_private_ip
}

output "firewall_public_ip" {
  description = "Azure Firewall public IP"
  value       = module.firewall.firewall_public_ip
}

output "vpn_gateway_public_ips" {
  description = "VPN Gateway public IPs (Active/Active)"
  value       = module.vpn.vpn_gateway_public_ips
}

output "dns_resolver_inbound_ip" {
  description = "DNS Private Resolver inbound endpoint IP (configure on-prem forwarder to this)"
  value       = module.dns.dns_resolver_inbound_ip
}

output "log_analytics_workspace_id" {
  description = "Log Analytics Workspace resource ID"
  value       = azurerm_log_analytics_workspace.main.id
}
