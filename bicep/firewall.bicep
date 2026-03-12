// =============================================================================
// Azure Firewall Premium Module
// Creates: Firewall Policy, Azure Firewall Premium, Public IPs, Diagnostics
// =============================================================================

param location string
param prefix string
param environment string
param firewallSubnetId string
param managementSubnetId string
param tags object
param logAnalyticsWorkspaceId string

// =============================================================================
// PUBLIC IP ADDRESSES
// =============================================================================

resource firewallPip 'Microsoft.Network/publicIPAddresses@2023-05-01' = {
  name: '${prefix}-fw-pip-${environment}'
  location: location
  tags: tags
  sku: {
    name: 'Standard'
    tier: 'Regional'
  }
  zones: ['1', '2', '3']
  properties: {
    publicIPAllocationMethod: 'Static'
    publicIPAddressVersion: 'IPv4'
  }
}

resource firewallMgmtPip 'Microsoft.Network/publicIPAddresses@2023-05-01' = {
  name: '${prefix}-fw-mgmt-pip-${environment}'
  location: location
  tags: tags
  sku: {
    name: 'Standard'
    tier: 'Regional'
  }
  zones: ['1', '2', '3']
  properties: {
    publicIPAllocationMethod: 'Static'
    publicIPAddressVersion: 'IPv4'
  }
}

// =============================================================================
// FIREWALL POLICY (Premium - enables IDPS, TLS Inspection)
// =============================================================================

resource firewallPolicy 'Microsoft.Network/firewallPolicies@2023-05-01' = {
  name: '${prefix}-fw-policy-${environment}'
  location: location
  tags: tags
  properties: {
    sku: {
      tier: 'Premium'
    }
    threatIntelMode: 'Alert'
    intrusionDetection: {
      mode: 'Alert'   // Change to 'Deny' in production
      configuration: {
        signatureOverrides: []
        bypassTrafficSettings: []
      }
    }
    transportSecurity: {
      certificateAuthority: null  // Configure CA cert for TLS inspection in production
    }
    dnsSettings: {
      enableProxy: true
      servers: []
    }
  }
}

// Rule Collection Group - Base Rules
resource ruleCollectionGroup 'Microsoft.Network/firewallPolicies/ruleCollectionGroups@2023-05-01' = {
  name: 'DefaultNetworkRuleCollectionGroup'
  parent: firewallPolicy
  properties: {
    priority: 200
    ruleCollections: [
      {
        ruleCollectionType: 'FirewallPolicyFilterRuleCollection'
        name: 'AllowSpokeToSpoke'
        priority: 100
        action: {
          type: 'Allow'
        }
        rules: [
          {
            ruleType: 'NetworkRule'
            name: 'Allow-Spoke1-to-Spoke2'
            ipProtocols: ['TCP', 'UDP']
            sourceAddresses: ['10.1.0.0/16']
            destinationAddresses: ['10.2.0.0/16']
            destinationPorts: ['*']
          }
          {
            ruleType: 'NetworkRule'
            name: 'Allow-Spoke2-to-Spoke1'
            ipProtocols: ['TCP', 'UDP']
            sourceAddresses: ['10.2.0.0/16']
            destinationAddresses: ['10.1.0.0/16']
            destinationPorts: ['*']
          }
        ]
      }
      {
        ruleCollectionType: 'FirewallPolicyFilterRuleCollection'
        name: 'AllowInternetAccess'
        priority: 200
        action: {
          type: 'Allow'
        }
        rules: [
          {
            ruleType: 'ApplicationRule'
            name: 'Allow-WindowsUpdate'
            protocols: [
              { protocolType: 'Https', port: 443 }
            ]
            fqdnTags: ['WindowsUpdate']
            sourceAddresses: ['10.0.0.0/8']
            terminateTLS: false
          }
          {
            ruleType: 'ApplicationRule'
            name: 'Allow-AzureServices'
            protocols: [
              { protocolType: 'Https', port: 443 }
            ]
            fqdnTags: ['MicrosoftActiveProtectionService', 'WindowsDiagnostics']
            sourceAddresses: ['10.0.0.0/8']
            terminateTLS: false
          }
        ]
      }
    ]
  }
}

// =============================================================================
// AZURE FIREWALL PREMIUM
// =============================================================================

resource azureFirewall 'Microsoft.Network/azureFirewalls@2023-05-01' = {
  name: '${prefix}-fw-${environment}'
  location: location
  tags: tags
  zones: ['1', '2', '3']
  properties: {
    sku: {
      name: 'AZFW_VNet'
      tier: 'Premium'
    }
    firewallPolicy: {
      id: firewallPolicy.id
    }
    ipConfigurations: [
      {
        name: 'fw-ipconfig'
        properties: {
          subnet: {
            id: firewallSubnetId
          }
          publicIPAddress: {
            id: firewallPip.id
          }
        }
      }
    ]
    managementIpConfiguration: {
      name: 'fw-mgmt-ipconfig'
      properties: {
        subnet: {
          id: managementSubnetId
        }
        publicIPAddress: {
          id: firewallMgmtPip.id
        }
      }
    }
  }
}

// =============================================================================
// DIAGNOSTIC SETTINGS
// =============================================================================

resource firewallDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-firewall'
  scope: azureFirewall
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'AzureFirewallApplicationRule'
        enabled: true
      }
      {
        category: 'AzureFirewallNetworkRule'
        enabled: true
      }
      {
        category: 'AzureFirewallDnsProxy'
        enabled: true
      }
      {
        category: 'AzureFirewallIDPSSignature'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
}

// =============================================================================
// OUTPUTS
// =============================================================================

output firewallId string = azureFirewall.id
output firewallPrivateIp string = azureFirewall.properties.ipConfigurations[0].properties.privateIPAddress
output firewallPublicIp string = firewallPip.properties.ipAddress
output firewallPolicyId string = firewallPolicy.id
