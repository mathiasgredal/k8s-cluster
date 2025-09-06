terraform {
  required_providers {
    docker = {
      source = "kreuzwerker/docker"
    }
    tailscale = {
      source = "tailscale/tailscale"
    }
    random = {
      source = "hashicorp/random"
    }
    talos = {
      source = "siderolabs/talos"
    }
  }
}

resource "random_id" "tailscale" {
  byte_length = 4
}

locals {
  tailscale_name = format("%s-k8s-node-%s", var.node_name, random_id.tailscale.hex)
}

resource "tailscale_tailnet_key" "tailscale" {
  reusable      = true
  ephemeral     = true
  preauthorized = true
  tags          = ["tag:ci"]
}

resource "docker_container" "tailscale" {
  image = "ghcr.io/tailscale/tailscale:v1.86.5"
  name  = format("%s_%s", var.node_name, "k8s_node_vpn")
  rm    = true
  devices {
    host_path = "/dev/net/tun"
  }
  capabilities {
    add = ["NET_ADMIN"]
  }
  env = [
    "TS_USERSPACE=false",
    "TS_EXTRA_ARGS=--advertise-tags=tag:ci",
    format("TS_AUTHKEY=%s", tailscale_tailnet_key.tailscale.key),
    format("TS_HOSTNAME=%s", local.tailscale_name)
  ]
  lifecycle {
    ignore_changes = [
      devices,
      capabilities
    ]
  }
}


resource "docker_container" "talos" {
  depends_on    = [docker_container.tailscale]
  image         = "ghcr.io/siderolabs/talos:v1.11.0"
  name          = format("%s_%s", var.node_name, "k8s_node")
  read_only     = true
  privileged    = true
  security_opts = ["seccomp=unconfined"]
  network_mode  = format("container:%s", docker_container.tailscale.name)
  // Needed for Cilium eBPF and XDP
  capabilities {
    add = ["SYS_ADMIN"]
  }
  ulimit {
    name = "memlock"
    hard = 1073741824
    soft = 1073741824
  }
  // Required mounts
  mounts {
    type   = "tmpfs"
    target = "/run"
  }
  mounts {
    type   = "tmpfs"
    target = "/system"
  }
  mounts {
    type   = "tmpfs"
    target = "/tmp"
  }
  mounts {
    type   = "volume"
    target = "/system/state"
  }
  mounts {
    type   = "volume"
    target = "/var"
  }
  mounts {
    type   = "volume"
    target = "/etc/cni"
  }
  mounts {
    type   = "volume"
    target = "/etc/kubernetes"
  }
  mounts {
    type   = "volume"
    target = "/usr/libexec/kubernetes"
  }
  mounts {
    type   = "volume"
    target = "/opt"
  }
  env = ["PLATFORM=container"]
  lifecycle {
    ignore_changes = [
      mounts,
      network_mode,
      security_opts,
      capabilities,
      ulimit
    ]
  }
}

data "tailscale_device" "device" {
  depends_on = [docker_container.tailscale]
  hostname   = local.tailscale_name
  wait_for   = "60s"
}


data "talos_machine_configuration" "this" {
  cluster_name     = var.cluster_name
  machine_type     = var.node_type
  cluster_endpoint = format("https://%s:6443", data.tailscale_device.device.addresses[0])
  machine_secrets  = var.talos_config.machine_secrets
}


resource "talos_machine_configuration_apply" "this" {
  client_configuration        = var.talos_config.client_configuration
  machine_configuration_input = data.talos_machine_configuration.this.machine_configuration
  node                        = data.tailscale_device.device.addresses[0]
  config_patches = [
    yamlencode({
      machine = {
        certSANs = [data.tailscale_device.device.addresses[0], var.existing_cluster_node_ip == null ? data.tailscale_device.device.addresses[0] : var.existing_cluster_node_ip]
      }
      cluster = {
        network = {
          cni = {
            name = "none"
          }
          hostname = var.node_name
        }
        proxy = {
          disabled = true
        }
      }
    })
  ]
}

resource "talos_machine_bootstrap" "this" {
  depends_on = [
    talos_machine_configuration_apply.this
  ]
  count                = var.bootstrap ? 1 : 0
  node                 = data.tailscale_device.device.addresses[0]
  endpoint             = data.tailscale_device.device.addresses[0]
  client_configuration = var.talos_config.client_configuration
}
