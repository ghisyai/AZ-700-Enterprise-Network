# Lab 03: Azure Firewall Premium + IDPS

**AZ-700 Domain:** Design and Implement Network Security  
**Estimated Time:** 30–45 minutes  
**Prerequisites:** Lab 02 completed

---

## Objectives

- Configure Azure Firewall Policy rule collections (Application, Network, DNAT)
- Enable and test IDPS (Intrusion Detection and Prevention System)
- Review firewall logs in Log Analytics
- Understand rule processing order and priorities

---

## Step 1: Test Default Deny Behaviour

Before adding rules, confirm that spoke-to-spoke traffic is blocked by the Firewall.

```bash
# Connect to vm-spoke1-test via Azure Bastion
# Then attempt to reach Spoke 2:
ping 10.2.1.4       # Should timeout
curl http://10.2.1.4  # Should fail

# Check firewall logs in Azure Portal:
# Monitor → Log Analytics → az700-law-dev
# Run this KQL query:
```

```kql
AzureDiagnostics
| where Category == "AzureFirewallNetworkRule"
| where TimeGenerated > ago(10m)
| project TimeGenerated, msg_s, Action_s
| order by TimeGenerated desc
```

You should see `Action: Deny` entries for your traffic attempts.

---

## Step 2: Add Network Rules (Spoke-to-Spoke)

```bash
# Get the Firewall Policy name
FW_POLICY=$(az network firewall policy list \
  --resource-group rg-az700-lab02 \
  --query '[0].name' -o tsv)

# Add rule collection group (or update existing)
az network firewall policy rule-collection-group collection add-filter-collection \
  --resource-group rg-az700-lab02 \
  --policy-name $FW_POLICY \
  --rule-collection-group-name DefaultNetworkRuleCollectionGroup \
  --name "AllowSpokeICMP" \
  --collection-priority 150 \
  --action Allow \
  --rule-name "Allow-Ping-Spoke1-to-Spoke2" \
  --rule-type NetworkRule \
  --source-addresses "10.1.0.0/16" \
  --destination-addresses "10.2.0.0/16" \
  --ip-protocols ICMP \
  --destination-ports "*"
```

Test again from Spoke 1 VM — ping to Spoke 2 should now succeed.

---

## Step 3: Add Application Rules (Internet Access)

```bash
# Allow spoke VMs to access specific FQDNs
az network firewall policy rule-collection-group collection add-filter-collection \
  --resource-group rg-az700-lab02 \
  --policy-name $FW_POLICY \
  --rule-collection-group-name DefaultNetworkRuleCollectionGroup \
  --name "AllowInternetFQDN" \
  --collection-priority 300 \
  --action Allow \
  --rule-name "Allow-Ubuntu-Repos" \
  --rule-type ApplicationRule \
  --source-addresses "10.1.0.0/16" "10.2.0.0/16" \
  --protocols Http=80 Https=443 \
  --target-fqdns "*.ubuntu.com" "security.ubuntu.com"
```

---

## Step 4: Configure a DNAT Rule (Inbound)

DNAT rules translate inbound traffic from the Firewall's public IP to a private IP.

```bash
# Get firewall public IP
FW_PIP=$(az network firewall show \
  --resource-group rg-az700-lab02 \
  --name az700-fw-dev \
  --query 'ipConfigurations[0].publicIpAddress.id' -o tsv | \
  xargs az network public-ip show --ids --query 'ipAddress' -o tsv)

echo "Firewall Public IP: $FW_PIP"

# Add DNAT rule to forward port 8080 → Spoke 1 VM port 80
az network firewall policy rule-collection-group collection add-nat-collection \
  --resource-group rg-az700-lab02 \
  --policy-name $FW_POLICY \
  --rule-collection-group-name DefaultNetworkRuleCollectionGroup \
  --name "InboundDNAT" \
  --collection-priority 100 \
  --action DNAT \
  --rule-name "PublicToSpoke1Web" \
  --source-addresses "*" \
  --destination-addresses $FW_PIP \
  --destination-ports 8080 \
  --ip-protocols TCP \
  --translated-address 10.1.1.4 \
  --translated-port 80
```

Test: `curl http://$FW_PIP:8080` from your local machine.

---

## Step 5: Review IDPS Signatures

```bash
# View current IDPS mode
az network firewall policy show \
  --resource-group rg-az700-lab02 \
  --name $FW_POLICY \
  --query 'intrusionDetection'

# Switch IDPS to Deny mode (blocks matching traffic)
az network firewall policy update \
  --resource-group rg-az700-lab02 \
  --name $FW_POLICY \
  --idps-mode Deny
```

### Test IDPS Detection (Safe Test)

IDPS can detect known attack patterns. To generate a test signature hit:

```bash
# From a spoke VM, run a curl with a known test signature
# This simulates a SQL injection attempt header (safe, just HTTP headers)
curl -H "User-Agent: () { :; }; echo test" http://example.com
```

Check logs:
```kql
AzureDiagnostics
| where Category == "AzureFirewallIDPSSignature"
| where TimeGenerated > ago(10m)
| project TimeGenerated, msg_s, SignatureId_d, Action_s
```

---

## Step 6: Review All Logs

```kql
// Application Rules
AzureDiagnostics
| where Category == "AzureFirewallApplicationRule"
| project TimeGenerated, Fqdn_s, Action_s, Protocol_s, SourceIP_s
| order by TimeGenerated desc
| take 50

// Network Rules  
AzureDiagnostics
| where Category == "AzureFirewallNetworkRule"
| project TimeGenerated, msg_s, Action_s
| order by TimeGenerated desc
| take 50

// Firewall health
AzureMetrics
| where ResourceProvider == "MICROSOFT.NETWORK"
| where MetricName == "FirewallHealth"
| summarize avg(Average) by bin(TimeGenerated, 5m)
| render timechart
```

---

## Key Concepts

### Rule Processing Order
1. **DNAT Rules** — Processed first (translate inbound traffic)
2. **Network Rules** — IP/port based, processed by priority
3. **Application Rules** — FQDN based, only for allowed protocols
4. **Threat Intelligence** — Applied last, can override allows

### IDPS vs NSG
- **NSG**: Layer 4 stateful firewall, simple allow/deny on port/IP
- **Azure Firewall IDPS**: Layer 7, inspects packet content for known attack signatures, CVEs, and malware

---

## Next Lab

[Lab 04: VPN Gateway S2S + P2S →](./04-vpn-gateway-lab.md)
