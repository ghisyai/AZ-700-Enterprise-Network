// =============================================================================
// AZ-700 Enterprise Network - Main Bicep Orchestration
// Deploys: Hub-Spoke VNets, Azure Firewall Premium, VPN Gateway, Private DNS
// =============================================================================

targetScope = 'resourceGroup'

@description('Azure region for all resources')
param location string = resourceGroup().location

@description('Environment name (dev/prod)')
@allowed(['dev', 'prod'])
param environment string = 'dev'

@description('Project prefix for resource naming')
param prefix string = 'az700'

@description('Hub VNet address space')
param hubAddressSpace string = '10.0.0.0/16'

@description('Spoke 1 VNet address space')
param spoke1AddressSpace string = '10.1.0.0/16'

@description('Spoke 2 VNet address space')
param spoke2AddressSpace string = '10.2.0.0/16'

@description('On-premises simulated address space')
param onPremAddressSpace string = '10.100.0.0/24'

@description('Shared key for VPN connection')
@secure()
param vpnSharedKey string

var tags = {
  project: 'AZ-700-Enterprise-Network'
  environment: environment
  managedBy: 'Bicep'
}

// =============================================================================
// LOG ANALYTICS WORKSPACE (Centralised Diagnostics)
// =============================================================================

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: '${prefix}-law-${environment}'
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
  }
}

// =============================================================================
// HUB VNET MODULE
// =============================================================================

module hubNetwork 'hub-vnet.bicep' = {
  name: 'deploy-hub-vnet'
  params: {
    location: location
    prefix: prefix
    environment: environment
    addressSpace: hubAddressSpace
    tags: tags
    logAnalyticsWorkspaceId: logAnalytics.id
  }
}

// =============================================================================
// SPOKE VNET MODULES (Reusable)
// =============================================================================

module spoke1Network 'spoke-vnet.bicep' = {
  name: 'deploy-spoke1-vnet'
  params: {
    location: location
    prefix: prefix
    environment: environment
    spokeName: 'spoke1'
    spokeNumber: 1
    addressSpace: spoke1AddressSpace
    appSubnetPrefix: '10.1.1.0/24'
    dbSubnetPrefix: '10.1.2.0/24'
    hubVnetId: hubNetwork.outputs.hubVnetId
    hubFirewallPrivateIp: firewall.outputs.firewallPrivateIp
    tags: tags
  }
}

module spoke2Network 'spoke-vnet.bicep' = {
  name: 'deploy-spoke2-vnet'
  params: {
    location: location
    prefix: prefix
    environment: environment
    spokeName: 'spoke2'
    spokeNumber: 2
    addressSpace: spoke2AddressSpace
    appSubnetPrefix: '10.2.1.0/24'
    dbSubnetPrefix: '10.2.2.0/24'
    hubVnetId: hubNetwork.outputs.hubVnetId
    hubFirewallPrivateIp: firewall.outputs.firewallPrivateIp
    tags: tags
  }
}

// =============================================================================
// AZURE FIREWALL PREMIUM MODULE
// =============================================================================

module firewall 'firewall.bicep' = {
  name: 'deploy-firewall'
  params: {
    location: location
    prefix: prefix
    environment: environment
    firewallSubnetId: hubNetwork.outputs.firewallSubnetId
    managementSubnetId: hubNetwork.outputs.firewallMgmtSubnetId
    tags: tags
    logAnalyticsWorkspaceId: logAnalytics.id
  }
}

// =============================================================================
// VPN GATEWAY MODULE
// =============================================================================

module vpnGateway 'vpn-gateway.bicep' = {
  name: 'deploy-vpn-gateway'
  params: {
    location: location
    prefix: prefix
    environment: environment
    gatewaySubnetId: hubNetwork.outputs.gatewaySubnetId
    onPremAddressSpace: onPremAddressSpace
    vpnSharedKey: vpnSharedKey
    tags: tags
    logAnalyticsWorkspaceId: logAnalytics.id
  }
}

// =============================================================================
// PRIVATE DNS MODULE
// =============================================================================

module privateDns 'private-dns.bicep' = {
  name: 'deploy-private-dns'
  params: {
    prefix: prefix
    environment: environment
    hubVnetId: hubNetwork.outputs.hubVnetId
    spoke1VnetId: spoke1Network.outputs.spokeVnetId
    spoke2VnetId: spoke2Network.outputs.spokeVnetId
    dnsResolverSubnetId: hubNetwork.outputs.dnsResolverSubnetId
    location: location
    tags: tags
  }
}

// =============================================================================
// OUTPUTS
// =============================================================================

output hubVnetId string = hubNetwork.outputs.hubVnetId
output spoke1VnetId string = spoke1Network.outputs.spokeVnetId
output spoke2VnetId string = spoke2Network.outputs.spokeVnetId
output firewallPrivateIp string = firewall.outputs.firewallPrivateIp
output firewallPublicIp string = firewall.outputs.firewallPublicIp
output vpnGatewayPublicIp string = vpnGateway.outputs.vpnGatewayPublicIp
output logAnalyticsWorkspaceId string = logAnalytics.id
