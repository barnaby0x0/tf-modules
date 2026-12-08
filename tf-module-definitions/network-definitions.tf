variable "net_configs" {
  description = "network configs list"
  default     = []
  type = list(object({
    zones = optional(list(object({
      id          = string
      mtu         = optional(number)
      dhcp        = optional(string)
      ipam        = optional(string)
      dns         = optional(string)
      dns_zone    = optional(string)
      nodes       = optional(list(string))
      reverse_dns = optional(string)
    })))
    vnets = optional(list(object({
      id   = string
      zone = string
    })))
    subnets = optional(list(object({
      cidr    = string
      vnet    = string
      gateway = string
      snat    = optional(bool, false)
      dhcp_range = optional(object({
        start_address = string
        end_address   = string
      }))
    })))
    ipsets = optional(list(object({
      name    = optional(string)
      comment = optional(string)
      cidrs = optional(list(object({
        name    = string
        comment = optional(string)
        nomatch = optional(bool)
      })))
    })))
    aliases = optional(list(object({
      node_name    = optional(string)
      vm_id        = optional(string)
      container_id = optional(string)
      name         = string
      cidr         = string
      comment      = optional(string)
    })))
    cluster_secgroups = optional(list(object({
      name    = string
      comment = optional(string)
      deploy  = optional(bool, true)
      rules = list(object({
        action         = optional(string)
        comment        = optional(string)
        dest           = optional(string)
        dport          = optional(string)
        enabled        = optional(bool)
        iface          = optional(string)
        log            = optional(string)
        macro          = optional(string)
        proto          = optional(string)
        security_group = optional(string)
        source         = optional(string)
        sport          = optional(string)
        type           = optional(string)
      }))
    })))
  }))
}

output "net_configs" {
  value = var.net_configs
}