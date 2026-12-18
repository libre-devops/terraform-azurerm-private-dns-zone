variable "create_default_privatelink_zones" {
  description = "Create the full canonical set of global Azure Private Link DNS zones (privatelink_dns_zones). Off by default."
  type        = bool
  default     = false
}

variable "create_regional_privatelink_zones" {
  description = "Create the region-specific privatelink zones for location: AKS (privatelink.<region>.azmk8s.io), Container Apps, Data Explorer (Kusto), Managed Prometheus, Azure Backup (privatelink.<geo code>.backup.windowsazure.com, with the geo code from region_code or the built-in list), and the older privatelink.<region>.backup.windowsazure.com and <region>.privatelink.afs.azure.net names. Requires location. Off by default."
  type        = bool
  default     = false
}

# Vnet links applied to every zone the module creates. The common case is linking all zones to the
# hub vnet; per-zone vnet_links (in private_dns_zones) are merged on top of these.
variable "default_vnet_links" {
  description = "Vnet links added to every zone this module creates, keyed by link name. Merged with any per-zone vnet_links. timeouts sets the link's create, read, update and delete timeouts (for example \"30m\"); each key left unset uses the provider's default."
  type = map(object({
    virtual_network_id   = string
    registration_enabled = optional(bool, false)
    resolution_policy    = optional(string)
    tags                 = optional(map(string))
    timeouts = optional(object({
      create = optional(string)
      read   = optional(string)
      update = optional(string)
      delete = optional(string)
    }), {})
  }))
  default = {}
}

variable "location" {
  description = "Azure region used only to render the regional privatelink zone names (for example uksouth in privatelink.uksouth.azmk8s.io). Required when create_regional_privatelink_zones is true; otherwise ignored."
  type        = string
  default     = null
}

# Forward zones, and any reverse zones you prefer to name explicitly (for example IPv6 ip6.arpa).
# Keyed by the full zone name. Reverse zones can also be derived from CIDRs, see reverse_dns_zone_cidrs.
variable "private_dns_zones" {
  description = <<-EOT
    Map of private DNS zones to create, keyed by zone name (for example "internal.example.com" or
    "1.168.192.in-addr.arpa").

    timeouts sets the zone's own create, read, update and delete timeouts (for example "30m"). Each key
    set here wins over the module-wide timeouts for this zone; a key unset in both uses the provider's
    default. Each vnet_links entry takes timeouts for that link in the same way.
  EOT
  type = map(object({
    soa_record = optional(object({
      email        = string
      expire_time  = optional(number)
      minimum_ttl  = optional(number)
      refresh_time = optional(number)
      retry_time   = optional(number)
      ttl          = optional(number)
      tags         = optional(map(string))
    }))
    timeouts = optional(object({
      create = optional(string)
      read   = optional(string)
      update = optional(string)
      delete = optional(string)
    }), {})
    vnet_links = optional(map(object({
      virtual_network_id   = string
      registration_enabled = optional(bool, false)
      resolution_policy    = optional(string)
      tags                 = optional(map(string))
      timeouts = optional(object({
        create = optional(string)
        read   = optional(string)
        update = optional(string)
        delete = optional(string)
      }), {})
    })), {})
  }))
  default = {}
}

variable "privatelink_dns_zones" {
  description = "The set of global Azure Private Link zone names created when create_default_privatelink_zones is true. Defaults to the canonical global set; override to trim or extend it. Zones for tenant-wide or shared private links (privatelink.azure.com, privatelink.wvd.microsoft.com, privatelink-global.wvd.microsoft.com, privatelink.fabric.microsoft.com, privatelink.purview-service.microsoft.com) are left out: a linked zone without the matching endpoint can break that service's name resolution for every linked network, so add them through private_dns_zones when you deploy those private links."
  type        = set(string)
  default = [
    "privatelink.azure-automation.net",
    "privatelink.agentsvc.azure-automation.net",
    "privatelink.database.windows.net",
    "privatelink.sql.database.windows.net",
    "privatelink.sql.azuresynapse.net",
    "privatelink.dev.azuresynapse.net",
    "privatelink.azuresynapse.net",
    "privatelink.blob.core.windows.net",
    "privatelink.table.core.windows.net",
    "privatelink.queue.core.windows.net",
    "privatelink.file.core.windows.net",
    "privatelink.web.core.windows.net",
    "privatelink.dfs.core.windows.net",
    "privatelink.documents.azure.com",
    "privatelink.mongo.cosmos.azure.com",
    "privatelink.cassandra.cosmos.azure.com",
    "privatelink.gremlin.cosmos.azure.com",
    "privatelink.table.cosmos.azure.com",
    "privatelink.postgres.database.azure.com",
    "privatelink.mysql.database.azure.com",
    "privatelink.mariadb.database.azure.com",
    "privatelink.vaultcore.azure.net",
    "privatelink.managedhsm.azure.net",
    "privatelink.batch.azure.com",
    "privatelink.search.windows.net",
    "privatelink.azurecr.io",
    "privatelink.azconfig.io",
    "privatelink.siterecovery.windowsazure.com",
    "privatelink.servicebus.windows.net",
    "privatelink.azure-devices.net",
    "privatelink.azure-devices-provisioning.net",
    "privatelink.eventgrid.azure.net",
    "privatelink.azurewebsites.net",
    "scm.privatelink.azurewebsites.net",
    "privatelink.api.azureml.ms",
    "privatelink.notebooks.azure.net",
    "privatelink.service.signalr.net",
    "privatelink.monitor.azure.com",
    "privatelink.oms.opinsights.azure.com",
    "privatelink.ods.opinsights.azure.com",
    "privatelink.datafactory.azure.net",
    "privatelink.adf.azure.com",
    "privatelink.redis.cache.windows.net",
    "privatelink.redisenterprise.cache.azure.net",
    "privatelink.purview.azure.com",
    "privatelink.purviewstudio.azure.com",
    "privatelink.digitaltwins.azure.net",
    "privatelink.azurehdinsight.net",
    "privatelink.his.arc.azure.com",
    "privatelink.guestconfiguration.azure.com",
    "privatelink.media.azure.net",
    "privatelink.azurestaticapps.net",
    "privatelink.prod.migration.windowsazure.com",
    "privatelink.azure-api.net",
    "privatelink.analysis.windows.net",
    "privatelink.pbidedicated.windows.net",
    "privatelink.tip1.powerquery.microsoft.com",
    "privatelink.directline.botframework.com",
    "privatelink.token.botframework.com",
    "privatelink.workspace.azurehealthcareapis.com",
    "privatelink.azuredatabricks.net",
    "privatelink.cognitiveservices.azure.com",
    "privatelink.openai.azure.com",
    "privatelink.blob.storage.azure.net",
    "privatelink.services.ai.azure.com",
    "privatelink.account.maps.azure.com",
    "privatelink.afs.azure.net",
    "privatelink.analytics.cosmos.azure.com",
    "privatelink.api.adu.microsoft.com",
    "privatelink.api.videoindexer.ai",
    "privatelink.attest.azure.net",
    "privatelink.azurehealthcareapis.com",
    "privatelink.azureiotcentral.com",
    "privatelink.dicom.azurehealthcareapis.com",
    "privatelink.dp.kubernetesconfiguration.azure.com",
    "privatelink.grafana.azure.com",
    "privatelink.mongocluster.cosmos.azure.com",
    "privatelink.postgres.cosmos.azure.com",
    "privatelink.prod.powerquery.microsoft.com",
    "privatelink.redis.azure.net",
    "privatelink.sqlx.cosmos.azure.com",
    "privatelink.ts.eventgrid.azure.net",
    "privatelink.webpubsub.azure.com"
  ]
}

variable "region_code" {
  description = "Azure Backup geo code for location (for example uks for uksouth), used to name the regional Azure Backup zone privatelink.<geo code>.backup.windowsazure.com. Looked up from location in the module's built-in list when null; set it for a region the list does not know yet."
  type        = string
  default     = null
}

variable "resource_group_id" {
  description = "The id of the resource group the zones are created in. The name is parsed from it; private DNS zones are global, so no location is needed."
  type        = string

  validation {
    condition     = can(provider::azurerm::parse_resource_id(var.resource_group_id)) && lower(provider::azurerm::parse_resource_id(var.resource_group_id).resource_type) == "resourcegroups"
    error_message = "resource_group_id must be a resource group id (…/resourceGroups/<name>)."
  }
}

# IPv4 CIDRs whose in-addr.arpa reverse lookup zone should be created.
# Octet-aligned prefixes (/8, /16, /24) derive the exact classful zone; anything else derives the
# documented classless dash form, exact to the range. IPv6 reverse (ip6.arpa) zones should be
# passed by name in private_dns_zones.
variable "reverse_dns_zone_cidrs" {
  description = "Set of IPv4 CIDRs to create in-addr.arpa reverse zones for. \"192.168.1.0/24\" creates \"1.168.192.in-addr.arpa\"; a non-octet prefix creates the documented classless dash-form zone, exact to the range (\"192.0.2.128/26\" creates \"128-26.2.0.192.in-addr.arpa\")."
  type        = set(string)
  default     = []

  validation {
    condition = alltrue([
      for c in var.reverse_dns_zone_cidrs :
      can(cidrhost(c, 0)) && !strcontains(c, ":") && tonumber(split("/", c)[1]) >= 8 && tonumber(split("/", c)[1]) <= 32
    ])
    error_message = "Each reverse_dns_zone_cidrs entry must be an IPv4 CIDR with a prefix between /8 and /32."
  }
}

variable "tags" {
  description = "Tags applied to every zone and vnet link created by the module."
  type        = map(string)
  default     = {}
}

variable "timeouts" {
  description = "Timeouts for every private DNS zone the module creates, generated ones included (create, read, update and delete, for example \"30m\"). A zone in private_dns_zones can set its own timeouts, which win key by key. Each key left unset uses the provider's default. Vnet links take their own timeouts in each link entry."
  type = object({
    create = optional(string)
    read   = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default  = {}
  nullable = false
}
