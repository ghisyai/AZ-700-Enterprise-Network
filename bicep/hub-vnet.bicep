// =============================================================================
// Hub VNet Module
// Creates: Hub VNet, all subnets, NSGs, Route Tables
// =============================================================================

param location string
param prefix string
param environment string
param addressSpace string
param tags object
param logAnalyticsWorkspaceId string

var hubVnetName = '${prefix}-hub-vnet-${environment}'

// Subnet address calculations based on hub space (assumes 10.0.0.0/16)
var firewallSubnet     = cidrSubnet(addressSpace, 26, 0)   // 10.0.0.0/26   - AzureFirewallSubnet
var firewallMgmtSubnet = cidrSubnet(addressSpace, 26, 1)   // 10.0.0.64/26  - AzureFirewallManagementSubnet
var gatewaySubnet      = cidrSubnet(addressSpace, 27, 4)   // 10.0.0.128/27 - GatewaySubnet
var bastionSubnet      = cidrSubnet(addressSpace, 27, 5)   // 10.0.0.160/27 - AzureBastionSubnet
var dnsResolverSubnet  = cidrSubnet(addressSpace, 28, 12)  // 10.0.0.192/28 - dns-inbound
var mgmtSubnet         = cidrSubnet(addressSpace, 24, 1)   // 10.0.1.0/24   - management

// =============================================================================
// NSG - Management Subnet
// =============================================================================

resource mgmtNsg 'Microsoft.Network/networkSecurityGroups@2023-05-01' = {
  name: '${prefix}-mgmt-nsg-${environment}'
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'Allow-HTTPS-Inbound'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: 'VirtualNetwork'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '443'
        }
      }
      {
        name: 'Allow-SSH-FromBastion'
        properties: {
          priority: 110
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: bastionSubnet
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '22'
        }
      }
      {
        name: 'Deny-All-Inbound'
        properties: {
          priority: 4096
          direction: 'Inbound'
          access: 'Deny'
          protocol: '*'
          sourceAddressPrefix: '*'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '*'
        }
      }
    ]
  }
}

// =============================================================================
// HUB VNET
// =============================================================================

resource hubVnet 'Microsoft.Network/virtualNetworks@2023-05-01' = {
  name: hubVnetName
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [addressSpace]
    }
    subnets: [
      {
        name: 'AzureFirewallSubnet'
        properties: {
          addressPrefix: firewallSubnet
        }
      }
      {
        name: 'AzureFirewallManagementSubnet'
        properties: {
          addressPrefix: firewallMgmtSubnet
        }
      }
      {
        name: 'GatewaySubnet'
        properties: {
          addressPrefix: gatewaySubnet
        }
      }
      {
        name: 'AzureBastionSubnet'
        properties: {
          addressPrefix: bastionSubnet
        }
      }
      {
        name: 'dns-inbound-subnet'
        properties: {
          addressPrefix: dnsResolverSubnet
          delegations: [
            {
              name: 'dns-resolver-delegation'
              properties: {
                serviceName: 'Microsoft.Network/dnsResolvers'
              }
            }
          ]
        }
      }
      {
        name: 'management-subnet'
        properties: {
          addressPrefix: mgmtSubnet
          networkSecurityGroup: {
            id: mgmtNsg.id
          }
        }
      }
    ]
  }
}

// =============================================================================
// DIAGNOSTIC SETTINGS
// =============================================================================

resource hubVnetDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-hub-vnet'
  scope: hubVnet
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        categoryGroup: 'allLogs'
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

output hubVnetId string = hubVnet.id
output hubVnetName string = hubVnet.name
output firewallSubnetId string = '${hubVnet.id}/subnets/AzureFirewallSubnet'
output firewallMgmtSubnetId string = '${hubVnet.id}/subnets/AzureFirewallManagementSubnet'
output gatewaySubnetId string = '${hubVnet.id}/subnets/GatewaySubnet'
output bastionSubnetId string = '${hubVnet.id}/subnets/AzureBastionSubnet'
output dnsResolverSubnetId string = '${hubVnet.id}/subnets/dns-inbound-subnet'
