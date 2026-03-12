# Lab 05: Private DNS Zones & Private Endpoints

**AZ-700 Domain:** Design and Implement Private Access to Azure Services  
**Estimated Time:** 30–40 minutes  
**Prerequisites:** Lab 02 completed

---

## Objectives

- Verify Private DNS Zone resolution across VNets
- Deploy a Storage Account with Private Endpoint
- Confirm DNS resolves to private IP (not public)
- Configure DNS Private Resolver for on-premises resolution
- Understand auto-registration vs manual DNS records

---

## Step 1: Verify DNS Zones Are Linked

```bash
# List all private DNS zones
az network private-dns zone list \
  --resource-group rg-az700-lab02 \
  --output table

# Check VNet links for contoso.internal
az network private-dns link vnet list \
  --resource-group rg-az700-lab02 \
  --zone-name contoso.internal \
  --output table

# Expected: hub-link, spoke1-link, spoke2-link all in "Succeeded" state
# Registration enabled = True for contoso.internal (auto-register VMs)
```

---

## Step 2: Deploy a Storage Account with Private Endpoint

```bash
STORAGE_NAME="az700stor${RANDOM}"

# Create Storage Account (public access disabled)
az storage account create \
  --resource-group rg-az700-lab02 \
  --name $STORAGE_NAME \
  --sku Standard_LRS \
  --allow-blob-public-access false \
  --public-network-access Disabled \
  --location australiaeast

echo "Storage Account: $STORAGE_NAME"

# Get spoke1 app-subnet ID
SUBNET_ID=$(az network vnet subnet show \
  --resource-group rg-az700-lab02 \
  --vnet-name az700-spoke1-vnet-dev \
  --name app-subnet \
  --query id -o tsv)

# Create Private Endpoint for Blob
az network private-endpoint create \
  --resource-group rg-az700-lab02 \
  --name pe-${STORAGE_NAME}-blob \
  --vnet-name az700-spoke1-vnet-dev \
  --subnet app-subnet \
  --private-connection-resource-id $(az storage account show -g rg-az700-lab02 -n $STORAGE_NAME --query id -o tsv) \
  --group-id blob \
  --connection-name "${STORAGE_NAME}-blob-conn"
```

---

## Step 3: Create DNS Zone Group (Auto-registers PE in DNS)

```bash
# This creates an A record in privatelink.blob.core.windows.net
az network private-endpoint dns-zone-group create \
  --resource-group rg-az700-lab02 \
  --endpoint-name pe-${STORAGE_NAME}-blob \
  --name "blob-dns-zone-group" \
  --private-dns-zone $(az network private-dns zone show \
    -g rg-az700-lab02 \
    -n "privatelink.blob.core.windows.net" \
    --query id -o tsv) \
  --zone-name "privatelink.blob.core.windows.net"
```

---

## Step 4: Verify DNS Resolution

From a VM in Spoke 1 (connected via Bastion):

```bash
# Resolve the storage account - should return a PRIVATE IP (10.1.x.x)
nslookup ${STORAGE_NAME}.blob.core.windows.net

# Expected output:
# Server: 168.63.129.16 (Azure DNS)
# Non-authoritative answer:
# Name:   ${STORAGE_NAME}.privatelink.blob.core.windows.net
# Address: 10.1.1.5   <-- Private IP (not a public Azure IP)

# If you get a public IP like 20.x.x.x, the DNS zone group isn't linked correctly
```

```bash
# From a machine WITHOUT VNet access - should get public IP
nslookup ${STORAGE_NAME}.blob.core.windows.net
# Address: 20.60.x.x   <-- Public IP (no private endpoint visibility)
```

---

## Step 5: Verify Private Endpoint NIC

```bash
# Get the Private Endpoint's private IP address
az network private-endpoint show \
  --resource-group rg-az700-lab02 \
  --name pe-${STORAGE_NAME}-blob \
  --query 'customDnsConfigs[].{fqdn:fqdn, ip:ipAddresses[0]}' \
  --output table

# Check DNS records in the private zone
az network private-dns record-set a list \
  --resource-group rg-az700-lab02 \
  --zone-name "privatelink.blob.core.windows.net" \
  --output table
```

---

## Step 6: DNS Private Resolver (On-Premises Forwarding)

The DNS Private Resolver inbound endpoint enables on-premises DNS servers to forward Azure private DNS queries to Azure.

```bash
# Get the inbound endpoint IP
az dns-resolver inbound-endpoint show \
  --resource-group rg-az700-lab02 \
  --dns-resolver-name az700-dns-resolver-dev \
  --inbound-endpoint-name inbound-endpoint \
  --query 'ipConfigurations[0].privateIpAddress' \
  --output tsv

# Example output: 10.0.0.196
```

**On your on-premises DNS server**, add a conditional forwarder:
```
Zone: contoso.internal       → Forward to: 10.0.0.196
Zone: azure.internal         → Forward to: 10.0.0.196
Zone: privatelink.blob.core.windows.net → Forward to: 10.0.0.196
```

This allows on-premises machines to resolve Azure private DNS names over the VPN tunnel.

---

## Step 7: Auto-Registration Test

When VMs are deployed in VNets linked to `contoso.internal` with `registrationEnabled: true`, their names are automatically registered.

```bash
# Deploy a VM and observe auto-registration
az vm create \
  --resource-group rg-az700-lab02 \
  --name vm-autoregtest \
  --image Ubuntu2204 \
  --size Standard_B1s \
  --vnet-name az700-spoke1-vnet-dev \
  --subnet app-subnet \
  --admin-username azureuser \
  --generate-ssh-keys

# Check if it auto-registered in DNS (takes ~30 seconds)
az network private-dns record-set a list \
  --resource-group rg-az700-lab02 \
  --zone-name contoso.internal \
  --output table

# Should show: vm-autoregtest → 10.1.1.x
```

---

## Key Concepts

### Private DNS vs Public DNS
- Public DNS: `storageaccount.blob.core.windows.net` → public IP
- Private DNS: `storageaccount.privatelink.blob.core.windows.net` → private IP
- Azure automatically creates a CNAME chain: `storageaccount.blob.core.windows.net` → `storageaccount.privatelink.blob.core.windows.net` → A record in private zone

### Why DNS Zone Groups?
When you create a Private Endpoint, Azure can automatically create and manage the DNS A record in the linked Private DNS Zone via a DNS Zone Group. Without this, you'd need to manually manage DNS records — error-prone at scale.

### DNS Private Resolver vs Custom DNS
| Approach | Pros | Cons |
|----------|------|------|
| Azure Private Resolver | Managed, HA, no VMs | Newer service, less familiar |
| Custom DNS VM (BIND/Windows) | Full control | Requires VM maintenance, patching |

---

## Next Lab

[Lab 06: ExpressRoute Concepts & Simulation →](./06-expressroute-simulation.md)
