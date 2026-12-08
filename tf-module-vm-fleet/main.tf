locals {
  all_entries = distinct(flatten(var.config_files))

  # distingue URL vs chemin local via un simple pattern
  remote_entries = [
    for f in local.all_entries : f if can(regex("^https?://", f))
  ]

  default_template_vars = {
    # http_server_url = var.http_server_url
  }

  merged_template_vars = merge(local.default_template_vars, var.template_vars)
}

data "http" "remote_config" {
  for_each = toset(local.remote_entries)
  url      = each.value
}

locals {
  # contenu templaté, source locale ou distante confondues
  content_by_source = {
    for f in local.all_entries :
    f => can(regex("^https?://", f))
      ? templatestring(data.http.remote_config[f].response_body, local.merged_template_vars)
      : templatefile(f, local.merged_template_vars)
  }

  templated_config_files = [
    for group in var.config_files : [
      for f in group : local.content_by_source[f]
    ]
  ]

  merged = {
    for idx, group in local.templated_config_files :
    "vm-${idx}" => jsondecode(provider::yamlutils::mergeyaml(group...))
  }

  pre_configs = [
    for _, v in local.merged : v
  ]
}

locals {
  configs = [
    for vm in local.pre_configs : merge(vm, {
      disks = {
        for disk_name, disk in try(vm.disks, {}) : disk_name => merge(disk, {
          speed = try(disk.speed, {})   # ← force la présence de speed partout
        })
      }
    })
  ]
}

module "vms" {
  source         = "git::https://gitlab.com/devops-0x0/tf-module-vms.git?ref=yamlutils"
  count          = var.fleet_type == "vm" ? 1 : 0
  vm_definitions = local.configs
}

module "containers" {
  source      = "git::https://gitlab.com/devops-0x0/tf-module-containers.git?ref=yamlutils"
  count       = var.fleet_type == "container" ? 1 : 0
  definitions = local.configs
}

