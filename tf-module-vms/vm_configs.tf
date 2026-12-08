module "config" {
  source     = "git::https://gitlab.com/devops-0x0/tf-module-definitions.git?ref=yamlutils"
  vm_configs = var.vm_definitions
}

locals {
  configs = module.config.vm_configs
}

output "definition" {
  value = local.configs
}
