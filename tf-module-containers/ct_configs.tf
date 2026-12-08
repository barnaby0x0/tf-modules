# locals {
#   ct_configs = flatten([
#     for file in fileset(var.ct_configs_dir, "*.yaml") : [
#       yamldecode(templatefile("${var.ct_configs_dir}/${file}", {
#         vpn_privatekey     = var.vpn_private_key
#         vpn_publickey      = var.vpn_public_key
#         vps_wg_public_ip   = var.vps_wg_public_ip
#         vps_wg_public_port = var.vps_wg_public_port
#       }))
#       # yamldecode(file("${var.ct_configs_dir}/${file}"))
#     ]
#   ])
# }



# locals {
#   ct_configs = flatten([
#     for content in var.definitions : [
#       yamldecode(
#         base64decode(content)
#       )
#     ]
#   ])
# }

module "config" {
  source     = "git::https://gitlab.com/devops-0x0/tf-module-definitions.git?ref=yamlutils"
  ct_configs = var.definitions
}

locals {
  configs = module.config.ct_configs
}

output "ct_configs" {
  value = local.configs
}
