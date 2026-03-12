# Lab 01: Prerequisites & Environment Setup

**Estimated Time:** 15–20 minutes

---

## Tools Required

| Tool | Version | Install |
|------|---------|---------|
| Azure CLI | >= 2.50.0 | `winget install Microsoft.AzureCLI` / `brew install azure-cli` |
| Bicep CLI | >= 0.20.0 | `az bicep install` |
| Terraform | >= 1.5.0 | [terraform.io/downloads](https://developer.hashicorp.com/terraform/downloads) |
| Git | Any | [git-scm.com](https://git-scm.com) |

---

## Step 1: Clone the Repository

```bash
git clone https://github.com/YOUR_USERNAME/az700-enterprise-network.git
cd az700-enterprise-network
```

---

## Step 2: Login to Azure

```bash
az login
az account list --output table
az account set --subscription "YOUR_SUBSCRIPTION_NAME_OR_ID"

# Verify correct subscription
az account show --query '{name:name, id:id}' --output table
```

---

## Step 3: Register Required Resource Providers

```bash
az provider register --namespace Microsoft.Network
az provider register --namespace Microsoft.Insights
az provider register --namespace Microsoft.OperationalInsights

# Check registration status
az provider show --namespace Microsoft.Network --query registrationState
```

---

## Step 4: Verify Bicep

```bash
az bicep version
# If not installed:
az bicep install
az bicep upgrade
```

---

## Step 5: Verify Terraform

```bash
terraform version
# Should show >= 1.5.0
terraform init  # Run from the terraform/ directory after cloning
```

---

## Step 6: Check Quotas

VPN Gateways and Azure Firewall have regional quotas. Verify before deploying:

```bash
# Check VPN Gateway quota in australiaeast
az vm list-usage --location australiaeast --output table | grep -i gateway

# Check Public IP quota (need ~6 for full deployment)
az network list-usages --location australiaeast \
  --query "[?name.value=='PublicIPAddresses'].{limit:limit, current:currentValue}" \
  --output table
```

If quotas are insufficient, request increases via Azure Portal → Subscriptions → Usage + Quotas.

---

## Next Lab

[Lab 02: Hub-Spoke Network Topology →](./02-hub-spoke-lab.md)
