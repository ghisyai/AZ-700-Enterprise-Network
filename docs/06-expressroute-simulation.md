# Lab 06: ExpressRoute — Concepts & Simulation

**AZ-700 Domain:** Design and Implement Hybrid Connectivity  
**Estimated Time:** 30 minutes (concepts + Portal walkthrough — no real ER circuit needed)  
**Note:** ExpressRoute circuits require a connectivity provider and cannot be fully simulated for free. This lab covers configuration, concepts, and a VNet-to-VNet simulation of the routing behaviour.

---

## Objectives

- Understand ExpressRoute circuit components and peering types
- Configure an ExpressRoute Gateway (without an active circuit)
- Understand coexistence of VPN Gateway + ExpressRoute
- Simulate ExpressRoute routing behaviour using VNet-to-VNet

---

## ExpressRoute Architecture Overview

```
On-Premises                  Provider Edge              Microsoft Edge
┌──────────┐    Dedicated    ┌──────────┐  MPLS/Dark   ┌──────────────────────┐
│  Router  │◄───connection──►│   CE     │◄────fibre───►│  Microsoft Edge      │
│ (AS65010)│    (1-100 Gbps) │  Router  │             │  (AS12076)           │
└──────────┘                 └──────────┘              │                      │
                                                        │  Private Peering     │
                                                        │  ├─ Azure VNets      │
                                                        │  └─ Hub-Spoke topo   │
                                                        │                      │
                                                        │  Microsoft Peering   │
                                                        │  └─ M365, Dynamics   │
                                                        └──────────────────────┘
```

---

## Step 1: Understand ExpressRoute Components

### Circuit
The physical/logical connection between your edge and Microsoft's edge. Created in Azure as a resource, then activated by your connectivity provider.

```bash
# This would create an ER circuit (requires a provider and incurs cost)
# Shown for reference only:
az network express-route create \
  --resource-group rg-az700-lab02 \
  --name er-circuit-contoso \
  --location australiaeast \
  --bandwidth 1000 \
  --peering-location "Melbourne" \
  --provider "Equinix" \
  --sku-family MeteredData \
  --sku-tier Standard

# After creation, your provider uses the Service Key to provision their side
az network express-route show \
  --resource-group rg-az700-lab02 \
  --name er-circuit-contoso \
  --query '{serviceKey:serviceKey, providerState:serviceProviderProvisioningState, circuitState:circuitProvisioningState}'
```

### Service Key
The unique identifier you give to your connectivity provider to link their provisioning to your Azure circuit. Keep this confidential.

---

## Step 2: Configure Private Peering

Private Peering connects your on-premises network to Azure VNets via BGP over the circuit.

```bash
# Configure Private Peering (requires circuit to be provisioned by provider first)
az network express-route peering create \
  --resource-group rg-az700-lab02 \
  --circuit-name er-circuit-contoso \
  --peering-type AzurePrivatePeering \
  --peer-asn 65010 \
  --primary-peer-subnet "192.168.100.0/30" \
  --secondary-peer-subnet "192.168.100.4/30" \
  --vlan-id 100

# The /30 subnets are used for the BGP peering links:
# Primary:    .1 (Microsoft) ↔ .2 (Customer)
# Secondary:  .5 (Microsoft) ↔ .6 (Customer) (redundant path)
```

---

## Step 3: Create ExpressRoute Gateway

An ExpressRoute Gateway is different from a VPN Gateway and must be deployed in the GatewaySubnet.

```bash
# Create ER-specific Public IP
az network public-ip create \
  --resource-group rg-az700-lab02 \
  --name er-gw-pip \
  --sku Standard \
  --location australiaeast

# Create ExpressRoute Gateway (Ultra-performance for FastPath)
# Note: ErGw3AZ = UltraPerformance, supports FastPath (bypasses GW for data plane)
az network vnet-gateway create \
  --resource-group rg-az700-lab02 \
  --name az700-ergw-dev \
  --vnet az700-hub-vnet-dev \
  --public-ip-address er-gw-pip \
  --gateway-type ExpressRoute \
  --sku ErGw2AZ \
  --location australiaeast

# ⏳ Takes ~25–45 minutes to deploy
```

### ExpressRoute Gateway SKUs
| SKU | Max Circuits | Throughput | FastPath |
|-----|-------------|------------|---------|
| Standard | 4 | 1 Gbps | No |
| HighPerformance | 8 | 2 Gbps | No |
| UltraPerformance | 16 | 10 Gbps | Yes |
| ErGw1AZ | 4 | 1 Gbps | No |
| ErGw2AZ | 8 | 2 Gbps | No |
| ErGw3AZ | 16 | 10 Gbps | Yes |

---

## Step 4: Connect Gateway to Circuit

```bash
# Link the ExpressRoute Gateway to the circuit
az network vpn-connection create \
  --resource-group rg-az700-lab02 \
  --name er-connection \
  --vnet-gateway1 az700-ergw-dev \
  --express-route-circuit2 er-circuit-contoso \
  --routing-weight 0
```

---

## Step 5: VPN + ExpressRoute Coexistence

You can run both VPN Gateway and ExpressRoute Gateway in the same Hub VNet. This is used for:
- **Failover**: ER as primary, VPN as backup
- **Migration**: Gradual cutover from VPN to ER

```bash
# Check both gateways exist in same VNet
az network vnet-gateway list \
  --resource-group rg-az700-lab02 \
  --query '[].{name:name, type:gatewayType, sku:sku.tier}' \
  --output table

# Coexistence requires:
# 1. GatewaySubnet must be /27 or larger (you have /27 ✓)
# 2. Both gateways use the same GatewaySubnet
# 3. UltraPerformance ER GW if using FastPath
```

---

## Step 6: FastPath

FastPath bypasses the ExpressRoute Gateway for data-plane traffic, sending packets directly to VNet VMs. The gateway is still used for control plane (route exchange).

```bash
# Enable FastPath on the connection (requires UltraPerformance/ErGw3AZ SKU)
az network vpn-connection update \
  --resource-group rg-az700-lab02 \
  --name er-connection \
  --express-route-gateway-bypass true
```

**Requirement:** Target VM must be in the Hub VNet or a directly peered VNet. FastPath does not work with VNets connected via NVA (Firewall) in the data path.

---

## Step 7: Simulate ER Routing (VNet-to-VNet)

Since we can't use a real ER circuit in the lab, use this Terraform config to create a second VNet + Gateway simulating the on-premises ER-connected site, and establish a VNet-to-VNet connection with matching BGP ASNs.

```bash
# The VNet-to-VNet connection with BGP mimics the routing behaviour of
# a real ExpressRoute private peering:
# - Routes are exchanged via BGP
# - Azure automatically propagates hub-spoke routes to the "on-prem" gateway
# - UDRs override BGP-learned routes when needed

# Check BGP learned routes (same as you'd see with real ER)
az network vnet-gateway list-learned-routes \
  --resource-group rg-az700-lab02 \
  --name az700-vpngw-dev \
  --output table
```

---

## Key Concepts Summary

### ExpressRoute vs VPN Gateway
| Aspect | ExpressRoute | VPN Gateway |
|--------|-------------|-------------|
| Connection | Private (provider) | Public internet |
| Bandwidth | Up to 100 Gbps | Up to 10 Gbps |
| Latency | Predictable | Variable |
| Cost | High (circuit + GW) | Low |
| SLA | 99.95% | 99.9% |
| Encryption | Optional (MACsec) | Always (IPsec) |

### Peering Types
- **Private Peering**: Connects to Azure VNets. Uses private IPs. BGP ASN 12076 on Microsoft side.
- **Microsoft Peering**: Connects to Microsoft 365, Dynamics, Azure public services. Uses public IPs with route filters.

### Route Propagation Priority
1. Directly connected (highest)
2. Static routes / UDRs
3. BGP learned routes (ExpressRoute has higher LocalPref than VPN)
4. System routes (lowest)

---

## Certification Exam Tips

- ExpressRoute circuits are created in Azure but **provisioned by the connectivity provider**
- The **Service Key** is what you hand to the provider
- Private Peering requires two `/30` subnets for primary and secondary BGP links
- **FastPath** requires UltraPerformance/ErGw3AZ and bypasses the gateway data plane
- ExpressRoute + VPN coexistence requires GatewaySubnet `/27` or larger
- **Global Reach** connects two ER-connected on-prem sites via Microsoft's backbone

---

## Cleanup All Labs

```bash
az group delete --name rg-az700-lab02 --yes --no-wait
az group delete --name rg-az700-onprem-sim --yes --no-wait
echo "✅ Cleanup initiated"
```

---

## 🎓 You've completed all AZ-700 lab modules!

Review the [README](../README.md) for a summary of what was covered.
