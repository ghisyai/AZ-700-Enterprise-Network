# Lab 04: VPN Gateway — Site-to-Site & Point-to-Site

**AZ-700 Domain:** Design and Implement Hybrid Connectivity  
**Estimated Time:** 45–60 minutes  
**Prerequisites:** Lab 02 completed (VPN Gateway deployed)

---

## Objectives

- Verify VPN Gateway Active/Active configuration
- Simulate a Site-to-Site (S2S) connection
- Configure Point-to-Site (P2S) with OpenVPN
- Test BGP route propagation
- Monitor tunnel status and diagnose connectivity

---

## Step 1: Verify Active/Active Configuration

```bash
# Confirm VPN Gateway is Active/Active with 2 public IPs
az network vnet-gateway show \
  --resource-group rg-az700-lab02 \
  --name az700-vpngw-dev \
  --query '{sku:sku.tier, activeActive:activeActive, enableBgp:enableBgp, bgpAsn:bgpSettings.asn}' \
  --output table

# Expected output:
# Sku         ActiveActive    EnableBgp    BgpAsn
# VpnGw2AZ   True            True         65515
```

```bash
# Get both public IPs
az network vnet-gateway show \
  --resource-group rg-az700-lab02 \
  --name az700-vpngw-dev \
  --query 'ipConfigurations[].{name:name, pip:publicIpAddress.id}' \
  --output table
```

---

## Step 2: Check Local Network Gateway (On-Prem Simulation)

```bash
az network local-gateway show \
  --resource-group rg-az700-lab02 \
  --name az700-lng-onprem-dev \
  --query '{gatewayIp:gatewayIpAddress, addressSpace:localNetworkAddressSpace, bgpAsn:bgpSettings.asn}' \
  --output table

# To update with a real on-premises public IP:
az network local-gateway update \
  --resource-group rg-az700-lab02 \
  --name az700-lng-onprem-dev \
  --gateway-ip-address <YOUR_REAL_PUBLIC_IP>
```

---

## Step 3: Check Connection Status

```bash
az network vpn-connection show \
  --resource-group rg-az700-lab02 \
  --name az700-vpn-conn-onprem-dev \
  --query '{status:connectionStatus, bytesSent:ingressBytesTransferred, bytesReceived:egressBytesTransferred, tunnelStatus:tunnelConnectionStatus}' \
  --output table

# Status will show "NotConnected" in lab unless you have a real VPN device
# For lab testing, see Step 5 (VNet-to-VNet simulation)
```

---

## Step 4: Configure Point-to-Site (P2S) VPN

P2S allows individual client machines to connect to the VNet over VPN.

### 4a: Generate Root Certificate (for certificate auth)

```bash
# On Linux/Mac - generate self-signed root cert
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout p2s-root.key \
  -out p2s-root.crt \
  -subj "/CN=AZ700-P2S-Root"

# Get base64 encoded cert data (strip header/footer lines)
P2S_CERT=$(openssl x509 -in p2s-root.crt -outform der | base64 -w 0)

echo $P2S_CERT
```

### 4b: Add Root Certificate to VPN Gateway

```bash
az network vnet-gateway root-cert create \
  --resource-group rg-az700-lab02 \
  --gateway-name az700-vpngw-dev \
  --name AZ700-P2S-Root \
  --public-cert-data $P2S_CERT
```

### 4c: Download VPN Client Config

```bash
# Generate VPN client package (Portal UI is easier for this step)
az network vnet-gateway vpn-client generate \
  --resource-group rg-az700-lab02 \
  --name az700-vpngw-dev \
  --processor-architecture Amd64
```

Download the ZIP, extract it, and use the OpenVPN config to connect.

---

## Step 5: Simulate S2S — VNet-to-VNet Connection (Lab Only)

Since we're in a lab without real on-premises hardware, we can simulate S2S by connecting two Azure VPN Gateways together.

```bash
# Create a second VNet + Gateway to simulate on-premises
az group create --name rg-az700-onprem-sim --location australiasoutheast

az network vnet create \
  --resource-group rg-az700-onprem-sim \
  --name vnet-onprem-sim \
  --address-prefix 10.100.0.0/16

az network vnet subnet create \
  --resource-group rg-az700-onprem-sim \
  --vnet-name vnet-onprem-sim \
  --name GatewaySubnet \
  --address-prefix 10.100.255.0/27

# Create Public IP + Gateway for "on-prem"
az network public-ip create \
  --resource-group rg-az700-onprem-sim \
  --name vpngw-onprem-pip \
  --sku Standard

az network vnet-gateway create \
  --resource-group rg-az700-onprem-sim \
  --name vpngw-onprem-sim \
  --vnet vnet-onprem-sim \
  --public-ip-address vpngw-onprem-pip \
  --gateway-type Vpn \
  --sku VpnGw1 \
  --vpn-type RouteBased \
  --asn 65010 \
  --no-wait

echo "⏳ Gateway creation takes ~25 mins. Come back after coffee."
```

---

## Step 6: Review BGP Routes

After establishing a connection (real or simulated):

```bash
# View BGP peer status
az network vnet-gateway list-bgp-peer-status \
  --resource-group rg-az700-lab02 \
  --name az700-vpngw-dev \
  --output table

# View learned BGP routes
az network vnet-gateway list-learned-routes \
  --resource-group rg-az700-lab02 \
  --name az700-vpngw-dev \
  --output table
```

---

## Step 7: Monitor VPN Metrics

```kql
// Tunnel bandwidth over time
AzureMetrics
| where ResourceProvider == "MICROSOFT.NETWORK"
| where MetricName == "TunnelAverageBandwidth"
| summarize avg(Average) by bin(TimeGenerated, 5m), ResourceId
| render timechart

// Tunnel packet drops
AzureMetrics
| where MetricName == "TunnelIngressPacketDropCount" or MetricName == "TunnelEgressPacketDropCount"
| summarize sum(Total) by bin(TimeGenerated, 5m), MetricName
| render barchart
```

---

## Key Concepts

### S2S vs P2S vs ExpressRoute
| Feature | S2S VPN | P2S VPN | ExpressRoute |
|---------|---------|---------|--------------|
| Bandwidth | Up to 10 Gbps | Up to 1 Gbps | Up to 100 Gbps |
| Latency | Variable (internet) | Variable | Predictable (private) |
| Use Case | Branch offices | Remote workers | Critical workloads |
| Cost | Low | Low | High |
| SLA | 99.9% | 99.9% | 99.95% |

### Active/Active vs Active/Passive
- **Active/Passive**: One tunnel active, other on standby. Failover takes 10–15s.
- **Active/Active**: Both tunnels carry traffic. Requires BGP. Failover ~1–5s.

### BGP with VPN
BGP eliminates the need to manually maintain address prefixes in Local Network Gateways. Routes are dynamically exchanged and updated automatically as the network changes.

---

## Next Lab

[Lab 05: Private DNS & Private Endpoints →](./05-private-dns-lab.md)
