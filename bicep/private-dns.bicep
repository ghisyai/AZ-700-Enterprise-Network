// =============================================================================
// Private DNS Module
// Creates: Private DNS Zones, VNet Links, DNS Private Resolver
// =============================================================================

param prefix string
param environment string
param hubVnetId string
param spoke1VnetId string
param spoke2VnetId string
param dnsResolverSubnetId string
param location string
param tags object

var dnsZones = [
  'contoso.internal'
  'azure.internal'
  'privatelink.blob.core.windows.net'
  'privatelink.database.windows.net'
  'privatelink.vaultcore.azure.net'
]

var vnetsToLink = [
  { name: 'hub', id: hubVnetId }
  { name: 'spoke1', id: spoke1VnetId }
  { name: 'spoke2', id: spoke2VnetId }
]

// =============================================================================
// PRIVATE DNS ZONES
// =============================================================================

resource privateDnsZones 'Microsoft.Network/privateDnsZones@2020-06-01' = [for zone in dnsZones: {
  name: zone
  location: 'global'
  tags: tags
}]

// =============================================================================
// VNET LINKS - Link all zones to all VNets
// =============================================================================

resource dnsZoneVnetLinks 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2020-06-01' = [for item in flatten([for zoneIndex in range(0, length(dnsZones)): [for vnet in vnetsToLink: {
  zoneName: dnsZones[zoneIndex]
  vnetName: vnet.name
  vnetId: vnet.id
  zoneIndex: zoneIndex
}]]): {
  name: '${item.zoneName}/${item.vnetName}-link'
  parent: privateDnsZones[item.zoneIndex]
  location: 'global'
  properties: {
    virtualNetwork: {
      id: item.vnetId
    }
    registrationEnabled: item.zoneName == 'contoso.internal' ? true : false  // Auto-registration only for internal zone
  }
}]

// =============================================================================
// DNS PRIVATE RESOLVER
// Enables conditional forwarding from on-premises to Azure Private DNS
// =============================================================================

resource dnsResolver 'Microsoft.Network/dnsResolvers@2022-07-01' = {
  name: '${prefix}-dns-resolver-${environment}'
  location: location
  tags: tags
  properties: {
    virtualNetwork: {
      id: hubVnetId
    }
  }
}

resource dnsResolverInboundEndpoint 'Microsoft.Network/dnsResolvers/inboundEndpoints@2022-07-01' = {
  name: 'inbound-endpoint'
  parent: dnsResolver
  location: location
  tags: tags
  properties: {
    ipConfigurations: [
      {
        subnet: {
          id: dnsResolverSubnetId
        }
        privateIpAllocationMethod: 'Dynamic'
      }
    ]
  }
}

// =============================================================================
// SAMPLE DNS RECORDS
// =============================================================================

resource contosoZone 'Microsoft.Network/privateDnsZones@2020-06-01' existing = {
  name: 'contoso.internal'
}

resource jumpboxRecord 'Microsoft.Network/privateDnsZones/A@2020-06-01' = {
  name: 'jumpbox'
  parent: contosoZone
  properties: {
    ttl: 300
    aRecords: [
      {
        ipv4Address: '10.0.1.4'  // Management subnet jumpbox
      }
    ]
  }
}

resource spoke1AppRecord 'Microsoft.Network/privateDnsZones/A@2020-06-01' = {
  name: 'app.spoke1'
  parent: contosoZone
  properties: {
    ttl: 300
    aRecords: [
      {
        ipv4Address: '10.1.1.4'
      }
    ]
  }
}

// =============================================================================
// OUTPUTS
// =============================================================================

output dnsResolverId string = dnsResolver.id
output dnsResolverInboundIp string = dnsResolverInboundEndpoint.properties.ipConfigurations[0].privateIpAddress
