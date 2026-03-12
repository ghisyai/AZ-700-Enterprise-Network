// =============================================================================
// Spoke VNet Module (Reusable)
// Creates: Spoke VNet, App + DB subnets, NSGs, UDR → Firewall, VNet Peering
// =============================================================================

param location string
param prefix string
param environment string
param spokeName string
param spokeNumber int
param addressSpace string
param appSubnetPrefix string
param dbSubnetPrefix string
param hubVnetId string
param hubFirewallPrivateIp string
param tags object

var spokeVnetName = '${prefix}-${spokeName}-vnet-${environment}'

// =============================================================================
// NSG - App Subnet
// =============================================================================

resource appNsg 'Microsoft.Network/networkSecurityGroups@2023-05-01' = {
  name: '${prefix}-${spokeName}-app-nsg-${environment}'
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
        name: 'Allow-HTTP-Inbound'
        properties: {
          priority: 110
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: 'VirtualNetwork'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '80'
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
// NSG - DB Subnet
// =============================================================================

resource dbNsg 'Microsoft.Network/networkSecurityGroups@2023-05-01' = {
  name: '${prefix}-${spokeName}-db-nsg-${environment}'
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'Allow-SQL-FromAppSubnet'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: appSubnetPrefix
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '1433'
        }
      }
      {
        name: 'Allow-PostgreSQL-FromAppSubnet'
        properties: {
          priority: 110
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: appSubnetPrefix
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '5432'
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
// ROUTE TABLE (UDR) - Force all traffic through Azure Firewall
// =============================================================================

resource udr 'Microsoft.Network/routeTables@2023-05-01' = {
  name: '${prefix}-${spokeName}-udr-${environment}'
  location: location
  tags: tags
  properties: {
    disableBgpRoutePropagation: true
    routes: [
      {
        name: 'DefaultRoute-ToFirewall'
        properties: {
          addressPrefix: '0.0.0.0/0'
          nextHopType: 'VirtualAppliance'
          nextHopIpAddress: hubFirewallPrivateIp
        }
      }
    ]
  }
}

// =============================================================================
// SPOKE VNET
// =============================================================================

resource spokeVnet 'Microsoft.Network/virtualNetworks@2023-05-01' = {
  name: spokeVnetName
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [addressSpace]
    }
    subnets: [
      {
        name: 'app-subnet'
        properties: {
          addressPrefix: appSubnetPrefix
          networkSecurityGroup: {
            id: appNsg.id
          }
          routeTable: {
            id: udr.id
          }
        }
      }
      {
        name: 'db-subnet'
        properties: {
          addressPrefix: dbSubnetPrefix
          networkSecurityGroup: {
            id: dbNsg.id
          }
          routeTable: {
            id: udr.id
          }
        }
      }
    ]
  }
}

// =============================================================================
// VNET PEERING - Spoke → Hub
// =============================================================================

resource spokePeeringToHub 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2023-05-01' = {
  name: '${spokeVnetName}-to-hub'
  parent: spokeVnet
  properties: {
    remoteVirtualNetwork: {
      id: hubVnetId
    }
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: true
    allowGatewayTransit: false
    useRemoteGateways: true  // Use Hub's VPN Gateway
  }
}

// =============================================================================
// VNET PEERING - Hub → Spoke (Must be deployed from hub scope)
// Note: In production, use a separate module or script for hub-side peering
// =============================================================================

resource hubPeeringToSpoke 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2023-05-01' = {
  name: '${last(split(hubVnetId, '/'))}-to-${spokeName}'
  scope: resourceGroup()  // Deploy in same RG
  properties: {
    remoteVirtualNetwork: {
      id: spokeVnet.id
    }
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: true
    allowGatewayTransit: true  // Hub shares its gateway
    useRemoteGateways: false
  }
}

// =============================================================================
// OUTPUTS
// =============================================================================

output spokeVnetId string = spokeVnet.id
output spokeVnetName string = spokeVnet.name
output appSubnetId string = '${spokeVnet.id}/subnets/app-subnet'
output dbSubnetId string = '${spokeVnet.id}/subnets/db-subnet'
output udrId string = udr.id
