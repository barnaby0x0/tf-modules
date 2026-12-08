resource "proxmox_virtual_environment_container" "ct" {
  # depends_on = [
  #   proxmox_virtual_environment_file.hook_script
  # ]
  for_each = { for ct in local.configs : ct.id => ct if ct.deploy }

  description = each.value.description
  tags        = each.value.tags

  vm_id     = each.value.vm_id
  node_name = each.value.target_node

  cpu {
    cores = each.value.cpu.cores
  }
  memory {
    dedicated = each.value.memory.dedicated
    swap      = try(each.value.memory.swap, null)
  }

  dynamic "network_interface" {
    for_each = each.value.network_interfaces
    content {
      name     = network_interface.value.name
      bridge   = network_interface.value.bridge
      firewall = network_interface.value.firewall
    }
  }

  dynamic "disk" {
    for_each = each.value.disks
    content {
      datastore_id = disk.value.datastore_id
      size         = disk.value.size
    }
  }

  dynamic "device_passthrough" {
    for_each = each.value.device_passthrough != null ? each.value.device_passthrough : []

    content {
      path       = device_passthrough.value.path
      deny_write = device_passthrough.value.deny_write
      gid        = device_passthrough.value.gid
      uid        = device_passthrough.value.uid
      mode       = device_passthrough.value.mode
    }
  }

  dynamic "mount_point" {
    for_each = coalesce(each.value.mount_points, {})
    content {
      volume    = mount_point.value.volume
      path      = mount_point.value.path
      size      = try(mount_point.value.size, null)
      read_only = try(mount_point.value.read_only, false)
    }
  }

  dynamic "idmap" {
    for_each = coalesce(each.value.idmaps, [])
    content {
      type         = idmap.value.type
      container_id = idmap.value.container_id
      host_id      = idmap.value.host_id
      size         = idmap.value.size
    }
  }

  initialization {
    hostname = each.value.hostname
    # entrypoint = lookup(each.value, "entrypoint", "")

    ip_config {
      dynamic "ipv4" {
        for_each = each.value.ipv4_configs
        content {
          address = ipv4.value.address
          gateway = ipv4.value.gateway
        }
      }
    }

    dynamic "dns" {
      for_each = each.value.dns != null ? [each.value.dns] : []

      content {
        domain  = dns.value.domain
        servers = dns.value.servers
      }
    }

    user_account {
      keys     = concat([trimspace(tls_private_key.ubuntu_container_key.public_key_openssh)], each.value.ssh_public_keys)
      password = random_password.ubuntu_container_password.result
    }
  }

  unprivileged = each.value.unprivileged

  features {
    nesting = each.value.features.nesting
  }

  operating_system {
    template_file_id = each.value.operating_system.template_file_id
    type             = each.value.operating_system.type
  }

  dynamic "startup" {
    for_each = each.value.startup[*]

    content {
      order      = try(startup.value.order, null)
      up_delay   = try(startup.value.up_delay, null)
      down_delay = try(startup.value.down_delay, null)
      # order      = startup.value.order
      # up_delay   = startup.value.up_delay
      # down_delay = startup.value.down_delay
    }
  }
  template = each.value.template
  # hook_script_file_id = proxmox_virtual_environment_file.hook_script.id
  # hook_script_file_id = try(proxmox_virtual_environment_file.hook_script[each.key].id, null)
}


resource "proxmox_virtual_environment_firewall_options" "ct_firewall" {
  # for_each = { for ct in local.configs : ct.id => ct if ct.deploy && ct.firewall_enabled }
  for_each = { for ct in local.configs : ct.id => ct if ct.deploy && ct.fw_options.enabled }

  node_name    = each.value.target_node
  container_id = proxmox_virtual_environment_container.ct[each.key].id

  enabled       = try(each.value.fw_options.enabled)
  dhcp          = try(each.value.fw_options.dhcp)
  input_policy  = try(each.value.fw_options.input_policy)
  output_policy = try(each.value.fw_options.output_policy)
  log_level_in  = try(each.value.fw_options.log_level_in)
  log_level_out = try(each.value.fw_options.log_level_out)
  ndp           = try(each.value.fw_options.ndp)
  ipfilter      = try(each.value.fw_options.ipfilter)
  radv          = try(each.value.fw_options.radv)
  macfilter     = try(each.value.fw_options.macfilter)

  depends_on = [
    proxmox_virtual_environment_container.ct
  ]
}

resource "proxmox_virtual_environment_firewall_rules" "inbound" {
  for_each = { for ct in local.configs : ct.id => ct if ct.deploy && ct.fw_options.enabled }
  depends_on = [
    proxmox_virtual_environment_container.ct
  ]

  node_name    = each.value.target_node
  container_id = proxmox_virtual_environment_container.ct[each.key].id

  dynamic "rule" {
    for_each = try(each.value.fw_rules, null) == null ? [] : each.value.fw_rules
    content {
      security_group = rule.value.security_group
      comment        = rule.value.comment
      iface          = rule.value.iface
      type           = rule.value.type
      action         = rule.value.action
      enabled        = rule.value.enabled
      dest           = rule.value.dest
      dport          = rule.value.dport
      proto          = rule.value.proto
      log            = rule.value.log
      source         = rule.value.source
      sport          = rule.value.sport
      macro          = rule.value.macro
    }
  }

  dynamic "rule" {
    for_each = try(each.value.secgroups, null) == null ? [] : each.value.secgroups
    content {
      security_group = rule.value.security_group
      comment        = rule.value.comment
      iface          = rule.value.iface
      enabled        = rule.value.enabled
    }
  }

}

resource "proxmox_virtual_environment_firewall_alias" "this" {
  for_each = { for ct in local.configs : ct.id => ct if ct.deploy && ct.fw_alias != null && ct.fw_alias.enabled }
  depends_on = [
    proxmox_virtual_environment_container.ct
  ]

  # node_name    = each.value.target_node
  # container_id = each.value.vm_id

  name = each.value.hostname
  cidr = each.value.fw_alias.cidr
  #  comment = "Managed by Terraform"
}


# resource "proxmox_virtual_environment_file" "hook_script" {
#   for_each = { for ct in local.configs : ct.id => ct if ct.deploy && ct.hooked }
#   content_type = "snippets"
#   datastore_id = "snippets"
#   node_name    = each.value.target_node
#   file_mode    = "0700"

#   source_raw {
#     data = <<-EOF
#       #!/usr/bin/env bash
#       VMID=$1
#       PHASE=$2
#       case "$PHASE" in
#         post-start)
#           mkdir -p /var/lib/lxc/$VMID/rootfs/opt/data
#           mount --bind /mnt/pve/paperless-nfs /var/lib/lxc/$VMID/rootfs/opt/data
#           ;;
#       esac
#       EOF
#     file_name = "bind-nfs-${each.value.vm_id}.sh"
#   }
# }


# resource "proxmox_virtual_environment_file" "hook_script" {
#   #provider     = proxmox.root
#   content_type = "snippets"
#   datastore_id = "snippets"
#   node_name    = "pve"
#   # Hook scripts must be executable, otherwise the Proxmox VE API will reject the configuration for the VM/CT.
#   file_mode = "0700"

#   source_raw {
#     data      = <<-EOF
#       #!/usr/bin/env bash
#       pct exec 910 -- bash -c 'apt-get update && apt-get install curl -y'
#       pct exec 910 -- bash -c 'mkdir -p /root/nginx'
#       pct exec 910 -- bash -c 'curl http://192.168.1.29:8080/files/nginxproxymanager/configs/docker-compose.yml -o /root/nginx/docker-compose.yml'
#       EOF
#     file_name = "prepare-hook.sh"
#   }
# }


# resource "proxmox_virtual_environment_file" "hook_script" {
#   content_type = "snippets"
#   datastore_id = "snippets"
#   node_name    = "pve"
#   file_mode    = "0700"

#   source_raw {
#     data = <<-EOF
#       #!/usr/bin/env bash

#       echo "DEBUG: ARGS = '$@'" >&2
#       echo "DEBUG: \$1 = '$1'" >&2  
#       echo "DEBUG: \$2 = '$2'" >&2
#       VMID=$1
#       PHASE=$2
#       echo "DEBUG: VMID=\$VMID PHASE=\$PHASE" >&2


#       # Hookscript pour CT $1, phase $2


#       case "$PHASE" in
#         pre-start)
#           echo "Pre-start pour CT $VMID: préparation" >&2
#           # Ici: commandes avant démarrage (ex: créer des fichiers)
#           ;;
#         post-start)
#           echo "Post-start pour CT $VMID: CT démarré, réseau up" >&2
#           # ATTENTION: $VMID est dynamique, pas hardcodé 910 !
#           pct exec $VMID -- bash -c 'apt-get update && apt-get install -y curl'
#           pct exec $VMID -- bash -c 'mkdir -p /root/nginx'
#           pct exec $VMID -- bash -c 'curl http://192.168.1.29:8080/files/nginxproxymanager/configs/docker-compose.yml -o /root/nginx/docker-compose.yml'
#           ;;
#         pre-stop)
#           echo "Pre-stop pour CT $VMID: arrêt" >&2
#           ;;
#         *)
#           echo "Phase inconnue: $PHASE" >&2
#           exit 1
#           ;;
#       esac
#       EOF
#     file_name = "prepare-hook.sh"
#   }
# }


#resource "proxmox_virtual_environment_download_file" "latest_ubuntu_22_jammy_lxc_img" {
#  content_type = "vztmpl"
#  datastore_id = "local"
#  node_name    = "first-node"
#  url          = "http://download.proxmox.com/images/system/ubuntu-20.04-standard_20.04-1_amd64.tar.gz"
#}

resource "random_password" "ubuntu_container_password" {
  length           = 16
  override_special = "_%@"
  special          = true
}

resource "tls_private_key" "ubuntu_container_key" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

# resource "time_sleep" "wait_for_boot" {
#   depends_on      = [proxmox_virtual_environment_container.ct]
#   create_duration = "30s"
# }


resource "null_resource" "restart_after_create" {
  for_each = {
    for ct in local.configs : ct.id => ct
    if ct.deploy
    && try(ct.provision.enable, false)
    && try(ct.provision.restart_before_provision, false)
  }

  depends_on = [proxmox_virtual_environment_container.ct]

  triggers = {
    container_id = proxmox_virtual_environment_container.ct[each.key].id
  }

  provisioner "local-exec" {
    command = <<-EOT
      ssh root@10.10.0.18 '
        pct reboot ${each.value.vm_id} &&
        sleep 15 &&
        pct exec ${each.value.vm_id} -- chown -R root:root /root/.ssh &&
        pct exec ${each.value.vm_id} -- chmod 700 /root/.ssh &&
        pct exec ${each.value.vm_id} -- chmod 600 /root/.ssh/authorized_keys
      '
    EOT
  }
}

resource "null_resource" "provision_lxc" {
  # depends_on = [time_sleep.wait_for_boot]
  depends_on = [
    proxmox_virtual_environment_container.ct,
    null_resource.restart_after_create # dépendance sur la resource, pas sur each.key précis
  ]
  for_each = { for ct in local.configs : ct.id => ct if ct.deploy && try(ct.provision.enable, false) }

  triggers = {
    vmid         = each.value.vm_id
    container_id = proxmox_virtual_environment_container.ct[each.key].id # force replay si le CT est recréé
  }

  provisioner "remote-exec" {
    connection {
      type        = "ssh"
      user        = "root"
      private_key = tls_private_key.ubuntu_container_key.private_key_pem
      host        = split("/", each.value.ipv4_configs[each.value.provision.connection.interface].address)[0]
      timeout     = "5m"
    }

    # inline = each.value.provision.inline
    # inline = [for line in each.value.provision.inline : replace(line, "__INDEX__", each.value.index)]
    # inline = [for line in each.value.provision.inline : replace(replace(line, "__INDEX__", each.value.index), "__REPLICA__", each.value.replicas)]
    inline = [
      for line in each.value.provision.inline : replace(
        replace(line, "__INDEX__", coalesce(each.value.index, "0")),
        "__REPLICA__", coalesce(each.value.replicas, "1")
      )
    ]
  }
}

# resource "null_resource" "convert_to_template" {
#   for_each = { for ct in local.configs : ct.id => ct if ct.deploy && ct.post_template }

#   depends_on = [
#     null_resource.provision_lxc,
#     proxmox_virtual_environment_container.ct
#   ]

#   triggers = {
#     vmid = each.value.vm_id
#   }

#   provisioner "remote-exec" {
#     connection {
#       type        = "ssh"
#       user        = "root"
#       private_key = var.pve_ssh_private_key
#       host        = each.value.target_node_ip
#       timeout     = "2m"
#     }

#     inline = [
#       "pct stop ${each.value.vm_id}",
#       "pct template ${each.value.vm_id}"
#     ]
#   }
# }

output "ubuntu_container_password" {
  value     = random_password.ubuntu_container_password.result
  sensitive = true
}

output "ubuntu_container_private_key" {
  value     = tls_private_key.ubuntu_container_key.private_key_pem
  sensitive = true
}

output "ubuntu_container_public_key" {
  value = tls_private_key.ubuntu_container_key.public_key_openssh
}
