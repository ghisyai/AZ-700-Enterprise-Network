# =============================================================================
# AZ-700 Enterprise Network - Terraform Variables
# =============================================================================

variable "location" {
  description = "Azure region for all resources"
  type        = string
  default     = "australiaeast"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be dev, staging, or prod."
  }
}

variable "prefix" {
  description = "Prefix for all resource names"
  type        = string
  default     = "az700"
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default = {
    project    = "AZ-700-Enterprise-Network"
    managedBy  = "Terraform"
  }
}

# =============================================================================
# NETWORKING
# =============================================================================

variable "hub_address_space" {
  description = "Hub VNet address space"
  type        = string
  default     = "10.0.0.0/16"
}

variable "spoke1_address_space" {
  description = "Spoke 1 VNet address space"
  type        = string
  default     = "10.1.0.0/16"
}

variable "spoke2_address_space" {
  description = "Spoke 2 VNet address space"
  type        = string
  default     = "10.2.0.0/16"
}

variable "on_prem_address_space" {
  description = "On-premises simulated address space"
  type        = string
  default     = "10.100.0.0/24"
}

variable "on_prem_public_ip" {
  description = "Simulated on-premises public IP for VPN"
  type        = string
  default     = "203.0.113.1"
}

# =============================================================================
# SECURITY
# =============================================================================

variable "vpn_shared_key" {
  description = "Shared key for VPN S2S connection"
  type        = string
  sensitive   = true
}

# =============================================================================
# FIREWALL
# =============================================================================

variable "firewall_sku_tier" {
  description = "Azure Firewall SKU tier"
  type        = string
  default     = "Premium"
  validation {
    condition     = contains(["Basic", "Standard", "Premium"], var.firewall_sku_tier)
    error_message = "Firewall SKU must be Basic, Standard, or Premium."
  }
}

variable "firewall_idps_mode" {
  description = "Azure Firewall IDPS mode"
  type        = string
  default     = "Alert"
  validation {
    condition     = contains(["Off", "Alert", "Deny"], var.firewall_idps_mode)
    error_message = "IDPS mode must be Off, Alert, or Deny."
  }
}

# =============================================================================
# VPN GATEWAY
# =============================================================================

variable "vpn_gateway_sku" {
  description = "VPN Gateway SKU"
  type        = string
  default     = "VpnGw2AZ"
}

variable "vpn_bgp_asn" {
  description = "BGP ASN for VPN Gateway"
  type        = number
  default     = 65515
}

variable "on_prem_bgp_asn" {
  description = "BGP ASN for on-premises network"
  type        = number
  default     = 65010
}

# =============================================================================
# LOG ANALYTICS
# =============================================================================

variable "log_retention_days" {
  description = "Log Analytics retention in days"
  type        = number
  default     = 30
  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 730
    error_message = "Retention must be between 30 and 730 days."
  }
}
