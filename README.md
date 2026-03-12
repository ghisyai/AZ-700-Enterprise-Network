# 🌐 AZ-700 Enterprise Azure Network Architecture

> A production-grade Azure networking project demonstrating core AZ-700 exam concepts: Hub-Spoke topology, Azure Firewall, VPN Gateway, ExpressRoute simulation, and Private DNS — deployed via Bicep and Terraform.

![Azure](https://img.shields.io/badge/Azure-Networking-0078D4?style=flat-square&logo=microsoftazure)
![Bicep](https://img.shields.io/badge/IaC-Bicep-5C2D91?style=flat-square)
![Terraform](https://img.shields.io/badge/IaC-Terraform-7B42BC?style=flat-square&logo=terraform)
![AZ-700](https://img.shields.io/badge/Exam-AZ--700-0078D4?style=flat-square)

---

## 📐 Architecture Overview

```
                        ┌─────────────────────────────────────────────────┐
                        │              Azure Virtual WAN (vWAN)            │
                        │                                                   │
  On-Premises ──────────┤  ┌──────────────────────────────────────────┐   │
  (Simulated)    S2S    │  │              HUB VNet (10.0.0.0/16)       │   │
  10.100.0.0/24  VPN    │  │                                           │   │
                        │  │  ┌─────────────┐   ┌──────────────────┐  │   │
  Branch Office ────────┤  │  │ Azure        │   │  VPN Gateway     │  │   │
  10.200.0.0/24  P2S    │  │  │ Firewall     │   │  (Active/Active) │  │   │
                        │  │  │ Premium      │   │                  │  │   │
                        │  │  │ 10.0.1.0/26  │   │  10.0.2.0/27    │  │   │
                        │  │  └──────┬───────┘   └────────┬─────────┘  │   │
                        │  │         │                     │            │   │
                        │  │  ┌──────▼─────────────────────▼──────┐    │   │
                        │  │  │         Route Table (UDR)          │    │   │
                        │  │  │    All traffic → Firewall          │    │   │
                        │  │  └──────┬──────────────────┬──────────┘    │   │
                        │  └─────────┼──────────────────┼───────────────┘   │
                        └───────────┼──────────────────┼────────────────────┘
                                    │ VNet Peering      │ VNet Peering
                         ┌──────────▼──────┐  ┌─────────▼────────┐
                         │  Spoke 1 VNet   │  │  Spoke 2 VNet    │
                         │  (10.1.0.0/16)  │  │  (10.2.0.0/16)   │
                         │                 │  │                   │
                         │  ┌───────────┐  │  │  ┌────────────┐  │
                         │  │ App Subnet│  │  │  │ App Subnet │  │
                         │  │10.1.1.0/24│  │  │  │10.2.1.0/24 │  │
                         │  └───────────┘  │  │  └────────────┘  │
                         │  ┌───────────┐  │  │  ┌────────────┐  │
                         │  │ DB Subnet │  │  │  │ DB Subnet  │  │
                         │  │10.1.2.0/24│  │  │  │10.2.2.0/24 │  │
                         │  └───────────┘  │  │  └────────────┘  │
                         └─────────────────┘  └──────────────────┘
                                  │                      │
                         ┌────────▼──────────────────────▼────────┐
                         │         Private DNS Zone                │
                         │      contoso.internal + azure.internal  │
                         │         + Private Endpoints             │
                         └─────────────────────────────────────────┘
```

---

## 🗂️ Project Structure

```
az700-enterprise-network/
├── README.md                    # This file
├── bicep/
│   ├── main.bicep               # Root orchestration template
│   ├── hub-vnet.bicep           # Hub VNet + subnets
│   ├── spoke-vnet.bicep         # Reusable spoke module
│   ├── firewall.bicep           # Azure Firewall Premium
│   ├── vpn-gateway.bicep        # VPN Gateway (Active/Active)
│   ├── private-dns.bicep        # Private DNS zones + links
│   └── parameters/
│       ├── dev.parameters.json
│       └── prod.parameters.json
├── terraform/
│   ├── main.tf                  # Root module
│   ├── variables.tf             # Input variables
│   ├── outputs.tf               # Outputs
│   ├── providers.tf             # AzureRM provider config
│   └── modules/
│       ├── hub/                 # Hub networking module
│       ├── spoke/               # Reusable spoke module
│       ├── firewall/            # Azure Firewall module
│       ├── vpn/                 # VPN Gateway module
│       └── dns/                 # Private DNS module
├── docs/
│   ├── 01-prerequisites.md
│   ├── 02-hub-spoke-lab.md
│   ├── 03-firewall-lab.md
│   ├── 04-vpn-gateway-lab.md
│   ├── 05-private-dns-lab.md
│   └── 06-expressroute-simulation.md
└── diagrams/
    └── architecture.drawio      # Editable diagram
```

---

## 🚀 Quick Start

### Prerequisites
- Azure CLI `>= 2.50.0`
- Bicep CLI `>= 0.20.0` or Terraform `>= 1.5.0`
- Azure subscription with Contributor access
- Resource Group pre-created (or use the bootstrap script below)

### Deploy with Bicep

```bash
# 1. Login and set subscription
az login
az account set --subscription "<YOUR_SUBSCRIPTION_ID>"

# 2. Create Resource Group
az group create \
  --name rg-az700-enterprise \
  --location australiaeast

# 3. Deploy full stack
az deployment group create \
  --resource-group rg-az700-enterprise \
  --template-file bicep/main.bicep \
  --parameters bicep/parameters/dev.parameters.json \
  --confirm-with-what-if
```

### Deploy with Terraform

```bash
# 1. Initialize
cd terraform
terraform init

# 2. Plan
terraform plan -var-file="dev.tfvars" -out=tfplan

# 3. Apply
terraform apply tfplan
```

---

## 🧪 Lab Modules

| Lab | Concept | AZ-700 Domain |
|-----|---------|---------------|
| [Lab 01](docs/01-prerequisites.md) | Environment Setup | All |
| [Lab 02](docs/02-hub-spoke-lab.md) | Hub-Spoke + VNet Peering | Design & Implement Core Networking |
| [Lab 03](docs/03-firewall-lab.md) | Azure Firewall Premium + IDPS | Design & Implement Network Security |
| [Lab 04](docs/04-vpn-gateway-lab.md) | VPN Gateway S2S + P2S | Design & Implement Hybrid Connectivity |
| [Lab 05](docs/05-private-dns-lab.md) | Private DNS + Private Endpoints | Design & Implement Private Access |
| [Lab 06](docs/06-expressroute-simulation.md) | ExpressRoute Concepts + Simulation | Design & Implement Hybrid Connectivity |

---

## 💡 Key Concepts Demonstrated

- **Hub-Spoke Topology** — Centralised network management with VNet peering
- **Azure Firewall Premium** — IDPS, TLS inspection, FQDN filtering, policy hierarchy
- **VPN Gateway** — Active/Active configuration, BGP routing, S2S + P2S connections
- **User Defined Routes (UDR)** — Force-tunnelling traffic through Azure Firewall
- **Private DNS Zones** — Auto-registration, conditional forwarding, DNS Private Resolver
- **Private Endpoints** — Secure PaaS access without public exposure
- **ExpressRoute** — Circuit concepts, peering types, FastPath

---

## 🏗️ Resources Deployed

| Resource | SKU | Purpose |
|----------|-----|---------|
| Hub VNet | — | 10.0.0.0/16 central network |
| Spoke VNet x2 | — | Workload isolation |
| Azure Firewall | Premium | Centralised east-west + north-south inspection |
| Firewall Policy | Premium | IDPS, App/Network/DNAT rules |
| VPN Gateway | VpnGw2AZ | Zone-redundant S2S/P2S connectivity |
| Local Network Gateway | — | On-prem simulation |
| Route Table (UDR) | — | Force tunnel to Firewall |
| Private DNS Zone x3 | — | Internal name resolution |
| DNS Private Resolver | — | Inbound/outbound forwarding |
| NSG x4 | — | Subnet-level traffic control |
| Log Analytics Workspace | — | Centralised diagnostics |

---

## 📊 Cost Estimate (Dev Environment)

> ⚠️ Estimated monthly cost if left running: **~$250–400 AUD/month**. Delete resources when not in use.

```bash
# Tear down everything
az group delete --name rg-az700-enterprise --yes --no-wait
# OR
terraform destroy -var-file="dev.tfvars"
```

---

## 📚 References

- [AZ-700 Exam Skills Outline](https://learn.microsoft.com/en-us/credentials/certifications/resources/study-guides/az-700)
- [Azure Networking Documentation](https://learn.microsoft.com/en-us/azure/networking/)
- [Azure Firewall Premium Features](https://learn.microsoft.com/en-us/azure/firewall/premium-features)
- [VPN Gateway Documentation](https://learn.microsoft.com/en-us/azure/vpn-gateway/)

---

## 🙋 About

Built as a hands-on study companion for the **Microsoft AZ-700: Designing and Implementing Microsoft Azure Networking Solutions** certification. All IaC is production-pattern code, not lab-only shortcuts.

*Feel free to fork, star ⭐, and adapt for your own AZ-700 prep.*
