# Lab 02: Hub-Spoke Network Topology & VNet Peering

**AZ-700 Domain:** Design and Implement Core Networking Infrastructure  
**Estimated Time:** 45–60 minutes  
**Cost:** ~$5–10 AUD for the lab duration

---

## Objectives

By the end of this lab you will be able to:
- Deploy a Hub-Spoke topology using Bicep or Terraform
- Configure VNet peering with gateway transit enabled
- Verify connectivity between spokes routes through the Hub
- Inspect effective routes on a spoke VM NIC

---

## Architecture Deployed

```
Hub VNet (10.0.0.0/16)
├── AzureFirewallSubnet     (10.0.0.0/26)
├── AzureFirewallManagementSubnet (10.0.0.64/26)
├── GatewaySubnet           (10.0.0.128/27)
├── AzureBastionSubnet      (10.0.0.160/27)
├── dns-inbound-subnet      (10.0.0.192/28)
└── management-subnet       (10.0.1.0/24)

Spoke 1 VNet (10.1.0.0/16)
├── app-subnet  (10.1.1.0/24) ←── UDR → Firewall
└── db-subnet   (10.1.2.0/24) ←── UDR → Firewall

Spoke 2 VNet (10.2.0.0/16)
├── app-subnet  (10.2.1.0/24) ←── UDR → Firewall
└── db-subnet   (10.2.2.0/24) ←── UDR → Firewall
```

---

## Step 1: Deploy the Infrastructure

### Option A: Bicep
```bash
az group create --name rg-az700-lab02 --location australiaeast

az deployment group create \
  --resource-group rg-az700-lab02 \
  --template-file bicep/main.bicep \
  --parameters environment=dev vpnSharedKey=LabKey123! \
  --confirm-with-what-if
```

### Option B: Terraform
```bash
cd terraform
terraform init
terraform plan -var="vpn_shared_key=LabKey123!" -out=tfplan
terraform apply tfplan
```

**⏳ Deployment takes approximately 30–40 minutes** (VPN Gateway is the bottleneck).

---

## Step 2: Verify VNet Peering

```bash
# Check peering status - should show "Connected" for both peerings
az network vnet peering list \
  --resource-group rg-az700-lab02 \
  --vnet-name az700-hub-vnet-dev \
  --output table

# You should see:
# Name                    PeeringState    AllowGatewayTransit    UseRemoteGateways
# hub-to-spoke1          Connected       True                   False
# hub-to-spoke2          Connected       True                   False
```

```bash
az network vnet peering list \
  --resource-group rg-az700-lab02 \
  --vnet-name az700-spoke1-vnet-dev \
  --output table

# You should see:
# Name              PeeringState    UseRemoteGateways    AllowForwardedTraffic
# spoke1-to-hub    Connected       True                 True
```

---

## Step 3: Deploy Test VMs (Optional - Incurs Cost)

```bash
# Deploy a small VM in Spoke 1 app-subnet for connectivity testing
az vm create \
  --resource-group rg-az700-lab02 \
  --name vm-spoke1-test \
  --image Ubuntu2204 \
  --size Standard_B1s \
  --vnet-name az700-spoke1-vnet-dev \
  --subnet app-subnet \
  --admin-username azureuser \
  --generate-ssh-keys \
  --no-wait

# Deploy a VM in Spoke 2
az vm create \
  --resource-group rg-az700-lab02 \
  --name vm-spoke2-test \
  --image Ubuntu2204 \
  --size Standard_B1s \
  --vnet-name az700-spoke2-vnet-dev \
  --subnet app-subnet \
  --admin-username azureuser \
  --generate-ssh-keys \
  --no-wait
```

---

## Step 4: Verify Effective Routes

```bash
# Get the NIC name of the spoke1 VM
NIC_ID=$(az vm show \
  --resource-group rg-az700-lab02 \
  --name vm-spoke1-test \
  --query 'networkProfile.networkInterfaces[0].id' -o tsv)

# Show effective routes - look for 0.0.0.0/0 pointing to VirtualAppliance (Firewall)
az network nic show-effective-route-table \
  --ids $NIC_ID \
  --output table
```

**Expected output includes:**
| Source | State | AddressPrefix | NextHopType | NextHopIP |
|--------|-------|---------------|-------------|-----------|
| User | Active | 0.0.0.0/0 | VirtualAppliance | 10.0.0.4 |
| VNetPeering | Active | 10.0.0.0/16 | VNetPeering | — |
| VNetPeering | Active | 10.2.0.0/16 | VNetPeering | — |

The `0.0.0.0/0 → VirtualAppliance` confirms your UDR is working and traffic flows through the Firewall.

---

## Step 5: Test Connectivity (requires VMs from Step 3)

```bash
# From Spoke 1 VM, ping Spoke 2 VM (traffic goes Hub → Firewall → Spoke 2)
# Connect via Bastion or serial console

ping 10.2.1.4    # Will fail until Firewall rules allow it — covered in Lab 03
traceroute 10.2.1.4  # Should show 10.0.0.4 (Firewall) as first hop
```

---

## Key Concepts to Understand

### Gateway Transit
When `allowGatewayTransit: true` is set on the Hub peering and `useRemoteGateways: true` on the Spoke peering, spokes can use the Hub's VPN Gateway to reach on-premises networks without each needing their own gateway. This is fundamental to Hub-Spoke design.

### Why UDRs Override System Routes
By default, Azure would route traffic between peered VNets directly. The UDR with `0.0.0.0/0 → Azure Firewall` forces all traffic (including inter-spoke) through the Firewall for inspection. Without UDRs, spokes would bypass the Firewall.

### Transitive Routing
VNet peering is **non-transitive** by default. Spoke1 cannot reach Spoke2 through the Hub unless you:
1. Force traffic via an NVA (Azure Firewall in this case), OR
2. Use Azure Virtual WAN

---

## Cleanup

```bash
# Delete test VMs (keep networking for Lab 03)
az vm delete --resource-group rg-az700-lab02 --name vm-spoke1-test --yes
az vm delete --resource-group rg-az700-lab02 --name vm-spoke2-test --yes

# Or delete entire lab
az group delete --name rg-az700-lab02 --yes --no-wait
```

---

## Next Lab

[Lab 03: Azure Firewall Premium + IDPS →](./03-firewall-lab.md)
