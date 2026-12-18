<!--
  Keep the title and badges OUTSIDE the centered <div>: the Terraform Registry's markdown renderer
  does not parse markdown inside an HTML block, so a # heading or [![badge]] in the div renders as
  literal text on the registry. Only the logo (HTML) goes in the div.
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="300">
    </picture>
  </a>
</div>

# Terraform Azure Private DNS Zone

Create Azure private DNS zones (forward, reverse, and the full Azure Private Link set) and link them to vnets.

[![CI](https://github.com/libre-devops/terraform-azurerm-private-dns-zone/actions/workflows/ci.yml/badge.svg)](https://github.com/libre-devops/terraform-azurerm-private-dns-zone/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/libre-devops/terraform-azurerm-private-dns-zone?sort=semver&label=release)](https://github.com/libre-devops/terraform-azurerm-private-dns-zone/releases/latest)
[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)
[![License](https://img.shields.io/github/license/libre-devops/terraform-azurerm-private-dns-zone)](./LICENSE)

---

## Overview

One module for every private DNS zone shape, unified into a single set and a single vnet-link pass.
Private DNS zones are global, so the module takes only the resource group id (no location, except to
render the regional privatelink zone names).

Zones come from four sources, all optional and combined:

- **Forward zones** you name in `private_dns_zones` (with an optional custom `soa_record`).
- **Reverse zones** two ways: named directly in `private_dns_zones` (including IPv6 `ip6.arpa`), or
  derived from IPv4 CIDRs in `reverse_dns_zone_cidrs` (`192.168.1.0/24` -> `1.168.192.in-addr.arpa`;
  a prefix off the /8, /16 and /24 boundaries derives the classless dash form, for example
  `192.0.2.128/26` -> `128-26.2.0.192.in-addr.arpa`).
- **The canonical Azure Private Link set** via `create_default_privatelink_zones` (80+ global zones,
  overridable through `privatelink_dns_zones`), plus the region-specific ones (AKS, Container Apps,
  Kusto, Managed Prometheus, Azure Backup, file sync) via `create_regional_privatelink_zones` and
  `location`. Azure Backup names its zone by the region's geo code
  (`privatelink.uks.backup.windowsazure.com` for uksouth), looked up from `location` or set with
  `region_code`; the older `privatelink.<region>.backup.windowsazure.com` and
  `<region>.privatelink.afs.azure.net` zones are still created so existing ones are not removed.
  Zones for tenant-wide or shared private links (`privatelink.azure.com`, the two Azure Virtual
  Desktop zones, `privatelink.fabric.microsoft.com`, `privatelink.purview-service.microsoft.com`) are
  not in the default set: a linked zone without the matching endpoint can break that service's name
  resolution for every linked network, so add them through `private_dns_zones` when you deploy those
  private links.

Vnet linking is unified: `default_vnet_links` is applied to **every** zone the module creates (the
usual "link all privatelink zones to the hub" case), and per-zone `vnet_links` are merged on top for
anything bespoke (for example enabling auto-registration on one forward zone). `check` blocks warn if
regional zones are requested without a location, or if two zones would auto-register the same vnet.

Every argument and block of both resources can be set through an input; nothing is left out.

**Timeouts:** `timeouts` sets the timeouts of every zone the module creates, generated ones included,
and a zone in `private_dns_zones` can set its own `timeouts`, which win key by key. Each vnet link
entry (in `default_vnet_links` or a zone's `vnet_links`) takes `timeouts` for that link. Every key is
optional with no default, so the provider's own default applies unless you set one.

Pairs with the [private-endpoint](https://github.com/libre-devops/terraform-azurerm-private-endpoint)
module: pass this module's resource group id as its `private_dns_zone_resource_group_id`, or this
module's `private_dns_zone_ids` output as its `private_dns_zone_ids_by_name`, and it looks each
endpoint's zones up by the target's type and subresource. Its `private_dns_zone_table` output is the
matching lookup (target type and subresource to zone names), and the default set here covers every
commercial zone in it apart from the tenant-wide ones above.

## Usage

```hcl
module "private_dns_zone" {
  source  = "libre-devops/private-dns-zone/azurerm"
  version = "~> 5.0"

  resource_group_id = module.rg.ids["rg-dns-hub-prd-001"]
  location          = "uksouth"
  tags              = module.tags.tags

  # Every canonical privatelink zone, all linked to the hub vnet.
  create_default_privatelink_zones = true
  default_vnet_links = {
    "hub" = { virtual_network_id = module.network.vnet_id }
  }

  # A forward zone and a reverse zone for the spoke range.
  private_dns_zones      = { "internal.example.com" = {} }
  reverse_dns_zone_cidrs = ["10.0.0.0/16"]
}
```

## Upgrading from 4.x

This release needs azurerm `>= 5.0.0, < 6.0.0`. No input changes: a 4.x call works as it is.

azurerm 5 removed `private_dns_zone_name` and `resource_group_name` from
`azurerm_private_dns_zone_virtual_network_link` in favour of `private_dns_zone_id`. The module creates
the zones itself and already set both from them, so it now passes each link its zone's id, and the
link stays in the zone's resource group. azurerm reads `private_dns_zone_id` back from each existing
link's own id when it refreshes, so a plan after the upgrade should not replace the links.

azurerm 5 also registers no resource providers by default. Private DNS zones and vnet links need
`Microsoft.Network`, so the calling stack's provider block should list it, for example
`resource_providers_to_register = ["Microsoft.Network"]`, as the examples do.

Everything else is new and optional: `timeouts`, and `timeouts` in each `private_dns_zones` entry and
in each vnet link entry.

## Examples

- [`examples/minimal`](./examples/minimal) - a single forward zone, no links.
- [`examples/complete`](./examples/complete) - a forward zone with a custom SOA and registration link,
  CIDR-derived reverse zones, the privatelink set (trimmed for speed), regional zones, a default hub
  link on every zone, and timeouts.

## Developing

Local work needs **PowerShell 7+** and **[`just`](https://github.com/casey/just)**, because the recipes
wrap the [LibreDevOpsHelpers](https://www.powershellgallery.com/packages/LibreDevOpsHelpers)
PowerShell module (the same engine the `libre-devops/terraform-azure` action runs in CI). Install
just with `brew install just`, or `uv tool add rust-just` then `uv run just <recipe>`.

Run `just` to list recipes: `just update-ldo-pwsh`, `just validate`, `just scan` (Trivy only),
`just pwsh-analyze`, `just plan`, `just apply`, `just destroy`, `just e2e` (apply then always destroy),
`just test`, `just schema-coverage` (every provider argument and block exposed; needs uv), and
`just docs`. Releasing is also `just`:
`just increment-release [patch|minor|major]` bumps, tags, and publishes a GitHub release, and the
Terraform Registry picks up the tag.

## Security scan exceptions

This module is scanned with [Trivy](https://github.com/aquasecurity/trivy); HIGH and CRITICAL
findings fail the build. There are currently **no exceptions**: private DNS zones and vnet links
carry no security posture Trivy evaluates. Waivers, if ever needed, live in
[`.trivyignore.yaml`](./.trivyignore.yaml) and are mirrored in a table here.

## Reference

The Requirements, Providers, Inputs, Outputs, and Resources below are generated by `terraform-docs`.
