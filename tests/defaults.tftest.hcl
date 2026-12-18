# Plan-time tests for the module. The azurerm provider is mocked, so no credentials, no
# features block, and no cloud calls are needed:
#   terraform init -backend=false && terraform test

mock_provider "azurerm" {}

variables {
  resource_group_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001"
  location          = "uksouth"
}

run "derives_reverse_zones_from_cidrs" {
  command = plan

  variables {
    reverse_dns_zone_cidrs = ["192.168.1.0/24", "10.0.0.0/16", "172.0.0.0/8"]
  }

  assert {
    condition     = contains(keys(azurerm_private_dns_zone.this), "1.168.192.in-addr.arpa")
    error_message = "A /24 should derive <third>.<second>.<first>.in-addr.arpa."
  }

  assert {
    condition     = contains(keys(azurerm_private_dns_zone.this), "0.10.in-addr.arpa")
    error_message = "A /16 should derive <second>.<first>.in-addr.arpa."
  }

  assert {
    condition     = contains(keys(azurerm_private_dns_zone.this), "172.in-addr.arpa")
    error_message = "A /8 should derive <first>.in-addr.arpa."
  }
}

run "creates_default_privatelink_zones" {
  command = plan

  variables {
    create_default_privatelink_zones = true
  }

  assert {
    condition     = contains(keys(azurerm_private_dns_zone.this), "privatelink.blob.core.windows.net")
    error_message = "The default privatelink set should include the blob zone."
  }

  assert {
    condition     = contains(keys(azurerm_private_dns_zone.this), "privatelink.vaultcore.azure.net")
    error_message = "The default privatelink set should include the key vault zone."
  }
}

run "renders_regional_zones_with_location" {
  command = plan

  variables {
    create_regional_privatelink_zones = true
    location                          = "uksouth"
  }

  assert {
    condition     = contains(keys(azurerm_private_dns_zone.this), "privatelink.uksouth.azmk8s.io")
    error_message = "Regional zones should be rendered with the location."
  }
}

run "links_every_zone_to_default_vnets" {
  command = plan

  variables {
    private_dns_zones = {
      "internal.example.com" = {}
      "10.in-addr.arpa"      = {}
    }
    default_vnet_links = {
      "hub" = {
        virtual_network_id = "/subscriptions/0000/resourceGroups/rg/providers/Microsoft.Network/virtualNetworks/vnet-hub"
      }
    }
  }

  assert {
    condition     = length(azurerm_private_dns_zone_virtual_network_link.this) == 2
    error_message = "default_vnet_links should produce one link per zone."
  }

  assert {
    condition     = azurerm_private_dns_zone_virtual_network_link.this["internal.example.com|hub"].registration_enabled == false
    error_message = "registration_enabled should default to false."
  }
}

run "derives_classless_dash_zones_for_non_octet_cidrs" {
  command = plan

  variables {
    reverse_dns_zone_cidrs = ["192.0.2.128/26", "10.114.0.0/22"]
  }

  assert {
    condition     = contains(keys(azurerm_private_dns_zone.this), "128-26.2.0.192.in-addr.arpa")
    error_message = "The Azure private reverse DNS documentation example (192.0.2.128/26) should derive 128-26.2.0.192.in-addr.arpa."
  }

  assert {
    condition     = contains(keys(azurerm_private_dns_zone.this), "0-22.114.10.in-addr.arpa")
    error_message = "A /22 should derive its exact classless dash-form zone."
  }
}

run "rejects_a_prefix_wider_than_slash_eight" {
  command = plan

  variables {
    reverse_dns_zone_cidrs = ["10.0.0.0/7"]
  }

  expect_failures = [var.reverse_dns_zone_cidrs]
}

# azurerm 5 links a vnet to a zone by the zone's id, not its name and resource group. The zone's id
# is only known after apply, so it is overridden here to check, at plan, that each link takes the id
# of its own zone.
run "links_take_their_zone_id" {
  # apply against the mocked provider, with each zone's id overridden to a valid one: overrides take
  # effect at apply in every Terraform the module supports (override_during = plan needs 1.11, and CI
  # tests the module's 1.9 floor).
  command = apply

  override_resource {
    target = azurerm_private_dns_zone.this["internal.example.com"]
    values = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Network/privateDnsZones/internal.example.com"
    }
  }

  override_resource {
    target = azurerm_private_dns_zone.this["10.in-addr.arpa"]
    values = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Network/privateDnsZones/10.in-addr.arpa"
    }
  }

  variables {
    private_dns_zones = {
      "internal.example.com" = {}
      "10.in-addr.arpa"      = {}
    }
    default_vnet_links = {
      "hub" = {
        virtual_network_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg/providers/Microsoft.Network/virtualNetworks/vnet-hub"
      }
    }
  }

  assert {
    condition     = azurerm_private_dns_zone_virtual_network_link.this["internal.example.com|hub"].private_dns_zone_id == azurerm_private_dns_zone.this["internal.example.com"].id
    error_message = "A vnet link should take its own zone's id as private_dns_zone_id."
  }

  assert {
    condition     = azurerm_private_dns_zone_virtual_network_link.this["10.in-addr.arpa|hub"].private_dns_zone_id == azurerm_private_dns_zone.this["10.in-addr.arpa"].id
    error_message = "Each zone's link should take that zone's id."
  }

  assert {
    condition     = azurerm_private_dns_zone_virtual_network_link.this["10.in-addr.arpa|hub"].private_dns_zone_id != azurerm_private_dns_zone.this["internal.example.com"].id
    error_message = "A link must not take another zone's id."
  }
}

run "timeouts_reach_zones_and_links" {
  command = plan

  variables {
    create_default_privatelink_zones = true
    privatelink_dns_zones            = ["privatelink.blob.core.windows.net"]
    timeouts                         = { create = "45m", delete = "40m" }
    private_dns_zones = {
      "internal.example.com" = {
        timeouts = { read = "3m", delete = "10m" }
        vnet_links = {
          "spoke" = {
            virtual_network_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg/providers/Microsoft.Network/virtualNetworks/vnet-spoke"
            timeouts           = { update = "25m" }
          }
        }
      }
    }
    default_vnet_links = {
      "hub" = {
        virtual_network_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg/providers/Microsoft.Network/virtualNetworks/vnet-hub"
        timeouts           = { create = "20m" }
      }
    }
  }

  assert {
    condition     = azurerm_private_dns_zone.this["privatelink.blob.core.windows.net"].timeouts.create == "45m" && azurerm_private_dns_zone.this["privatelink.blob.core.windows.net"].timeouts.delete == "40m"
    error_message = "The module-wide timeouts should reach a generated zone."
  }

  assert {
    condition     = azurerm_private_dns_zone.this["privatelink.blob.core.windows.net"].timeouts.read == null && azurerm_private_dns_zone.this["privatelink.blob.core.windows.net"].timeouts.update == null
    error_message = "Timeouts the caller leaves out should stay unset, so the provider's defaults apply."
  }

  assert {
    condition     = azurerm_private_dns_zone.this["internal.example.com"].timeouts.delete == "10m" && azurerm_private_dns_zone.this["internal.example.com"].timeouts.read == "3m"
    error_message = "A declared zone's own timeouts should win over the module-wide ones."
  }

  assert {
    condition     = azurerm_private_dns_zone.this["internal.example.com"].timeouts.create == "45m"
    error_message = "A key a declared zone leaves unset should fall back to the module-wide timeouts."
  }

  assert {
    condition     = azurerm_private_dns_zone_virtual_network_link.this["privatelink.blob.core.windows.net|hub"].timeouts.create == "20m"
    error_message = "A default vnet link's timeouts should reach the link on every zone."
  }

  assert {
    condition     = azurerm_private_dns_zone_virtual_network_link.this["internal.example.com|spoke"].timeouts.update == "25m"
    error_message = "A per-zone vnet link's timeouts should reach that link."
  }
}

run "timeouts_unset_by_default" {
  command = plan

  variables {
    private_dns_zones = { "internal.example.com" = {} }
    default_vnet_links = {
      "hub" = {
        virtual_network_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg/providers/Microsoft.Network/virtualNetworks/vnet-hub"
      }
    }
  }

  assert {
    condition     = alltrue([for k, v in azurerm_private_dns_zone.this["internal.example.com"].timeouts : v == null])
    error_message = "No zone timeout should be set unless the caller sets one."
  }

  assert {
    condition     = alltrue([for k, v in azurerm_private_dns_zone_virtual_network_link.this["internal.example.com|hub"].timeouts : v == null])
    error_message = "No vnet link timeout should be set unless the caller sets one."
  }
}

run "default_privatelink_zones_cover_the_private_endpoint_zone_table" {
  command = plan

  variables {
    create_default_privatelink_zones = true
  }

  assert {
    condition = alltrue([for z in [
      "privatelink.services.ai.azure.com",
      "privatelink.cognitiveservices.azure.com",
      "privatelink.openai.azure.com",
      "privatelink.sqlx.cosmos.azure.com",
      "privatelink.ts.eventgrid.azure.net",
      "privatelink.prod.powerquery.microsoft.com",
    ] : contains(keys(azurerm_private_dns_zone.this), z)])
    error_message = "The default set should include the zones the private-endpoint module's zone table lists, Foundry Tools' three included."
  }

  assert {
    condition     = !contains(keys(azurerm_private_dns_zone.this), "privatelink.azure.com") && !contains(keys(azurerm_private_dns_zone.this), "privatelink-global.wvd.microsoft.com")
    error_message = "Zones for tenant-wide private links should stay out of the default set."
  }
}

run "renders_the_newer_regional_zones" {
  command = plan

  variables {
    create_regional_privatelink_zones = true
    location                          = "uksouth"
  }

  assert {
    condition = alltrue([for z in [
      "privatelink.uksouth.azurecontainerapps.io",
      "privatelink.uksouth.prometheus.monitor.azure.com",
      "privatelink.uks.backup.windowsazure.com",
      "privatelink.uksouth.backup.windowsazure.com",
      "uksouth.privatelink.afs.azure.net",
    ] : contains(keys(azurerm_private_dns_zone.this), z)])
    error_message = "Regional zones should include Container Apps, Managed Prometheus and the geo-code Azure Backup zone, and keep the older names."
  }
}

run "region_code_names_the_backup_zone" {
  command = plan

  variables {
    create_regional_privatelink_zones = true
    location                          = "futureregion"
    region_code                       = "FRG"
  }

  assert {
    condition     = contains(keys(azurerm_private_dns_zone.this), "privatelink.frg.backup.windowsazure.com")
    error_message = "region_code should name the Azure Backup zone for a region the built-in list lacks."
  }
}

run "warns_when_no_backup_region_code_is_known" {
  command = plan

  variables {
    create_regional_privatelink_zones = true
    location                          = "futureregion"
  }

  assert {
    condition     = !anytrue([for z in keys(azurerm_private_dns_zone.this) : startswith(z, "privatelink.") && endswith(z, ".backup.windowsazure.com") && z != "privatelink.futureregion.backup.windowsazure.com"])
    error_message = "Without a geo code no geo-code Azure Backup zone should be created."
  }

  expect_failures = [check.regional_zones_have_backup_region_code]
}
