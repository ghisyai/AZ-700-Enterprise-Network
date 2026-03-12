// =============================================================================
// VPN Gateway Module (Active/Active with BGP)
// Creates: Zone-redundant VPN Gateway, Local Network Gateway, VPN Connection
// =============================================================================

param location string
param prefix string
param environment string
param gatewaySubnetId string
param onPremAddressSpace string
param tags object
param logAnalyticsWorkspaceId string

@secure()
param vpnSharedKey string

@description('Simulated on-premises public IP (use any valid public IP for lab)')
param onPremPublicIp string = '203.0.113.1'  // TEST-NET - replace with real IP

// =============================================================================
// PUBLIC IP ADDRESSES (Zone-redundant, Active/Active)
// =============================================================================

resource vpnPip1 'Microsoft.Network/publicIPAddresses@2023-05-01' = {
  name: '${prefix}-vpngw-pip1-${environment}'
  location: location
  tags: tags
  sku: {
    name: 'Standard'
    tier: 'Regional'
  }
  zones: ['1', '2', '3']
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

resource vpnPip2 'Microsoft.Network/publicIPAddresses@2023-05-01' = {
  name: '${prefix}-vpngw-pip2-${environment}'
  location: location
  tags: tags
  sku: {
    name: 'Standard'
    tier: 'Regional'
  }
  zones: ['1', '2', '3']
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

// =============================================================================
// VPN GATEWAY (VpnGw2AZ - Zone Redundant, BGP enabled, Active/Active)
// =============================================================================

resource vpnGateway 'Microsoft.Network/virtualNetworkGateways@2023-05-01' = {
  name: '${prefix}-vpngw-${environment}'
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'VpnGw2AZ'
      tier: 'VpnGw2AZ'
    }
    gatewayType: 'Vpn'
    vpnType: 'RouteBased'
    enableBgp: true
    activeActive: true        // Active/Active for high availability
    bgpSettings: {
      asn: 65515              // Azure default ASN for VPN Gateway
    }
    ipConfigurations: [
      {
        name: 'vnetGatewayConfig1'
        properties: {
          subnet: {
            id: gatewaySubnetId
          }
          publicIPAddress: {
            id: vpnPip1.id
          }
          privateIPAllocationMethod: 'Dynamic'
        }
      }
      {
        name: 'vnetGatewayConfig2'
        properties: {
          subnet: {
            id: gatewaySubnetId
          }
          publicIPAddress: {
            id: vpnPip2.id
          }
          privateIPAllocationMethod: 'Dynamic'
        }
      }
    ]
    vpnClientConfiguration: {
      vpnClientAddressPool: {
        addressPrefixes: ['172.16.0.0/24']  // P2S client pool
      }
      vpnClientProtocols: [
        'OpenVPN'
        'IkeV2'
      ]
    }
  }
}

// =============================================================================
// LOCAL NETWORK GATEWAY (Represents on-premises network)
// =============================================================================

resource localNetworkGateway 'Microsoft.Network/localNetworkGateways@2023-05-01' = {
  name: '${prefix}-lng-onprem-${environment}'
  location: location
  tags: tags
  properties: {
    localNetworkAddressSpace: {
      addressPrefixes: [onPremAddressSpace]
    }
    gatewayIpAddress: onPremPublicIp
    bgpSettings: {
      asn: 65010              // On-premises BGP ASN
      bgpPeeringAddress: '10.100.0.254'
    }
  }
}

// =============================================================================
// VPN CONNECTION (S2S - Site to Site)
// =============================================================================

resource vpnConnection 'Microsoft.Network/connections@2023-05-01' = {
  name: '${prefix}-vpn-conn-onprem-${environment}'
  location: location
  tags: tags
  properties: {
    connectionType: 'IPsec'
    virtualNetworkGateway1: {
      id: vpnGateway.id
      properties: {}
    }
    localNetworkGateway2: {
      id: localNetworkGateway.id
      properties: {}
    }
    sharedKey: vpnSharedKey
    enableBgp: true
    ipsecPolicies: [
      {
        ikeEncryption: 'AES256'
        ikeIntegrity: 'SHA256'
        dhGroup: 'DHGroup14'
        ipsecEncryption: 'AES256'
        ipsecIntegrity: 'SHA256'
        pfsGroup: 'PFS14'
        saLifeTimeSeconds: 28800
        saDataSizeKilobytes: 0
      }
    ]
  }
}

// =============================================================================
// DIAGNOSTIC SETTINGS
// =============================================================================

resource vpnGwDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-vpngw'
  scope: vpnGateway
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'GatewayDiagnosticLog'
        enabled: true
      }
      {
        category: 'TunnelDiagnosticLog'
        enabled: true
      }
      {
        category: 'RouteDiagnosticLog'
        enabled: true
      }
      {
        category: 'IKEDiagnosticLog'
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

output vpnGatewayId string = vpnGateway.id
output vpnGatewayPublicIp string = vpnPip1.properties.ipAddress
output vpnGatewayPublicIp2 string = vpnPip2.properties.ipAddress
output localNetworkGatewayId string = localNetworkGateway.id
