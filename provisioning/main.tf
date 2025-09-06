terraform {
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "3.6.2"
    }
    tailscale = {
      source  = "tailscale/tailscale"
      version = "0.21.1"
    }
    random = {
      source  = "hashicorp/random"
      version = "3.7.2"
    }
    talos = {
      source  = "siderolabs/talos"
      version = "0.9.0"
    }
    local = {
      source  = "hashicorp/local"
      version = "2.5.3"
    }
  }
}

locals {
  cluster_name = "mycluster"
  env          = { for tuple in regexall("(.*?)=(.*)", file(format("%s/../.env", path.root))) : tuple[0] => tuple[1] }
}

provider "tailscale" {
  // Permissions: core:read, auth_keys
  oauth_client_id     = local.env["TAILSCALE_OAUTH_CLIENT_ID"]
  oauth_client_secret = local.env["TAILSCALE_OAUTH_CLIENT_SECRET"]
}

provider "docker" {
  alias = "machine_a"
}

provider "docker" {
  alias    = "machine_b"
  host     = "ssh://mathias@gredal.dev"
  ssh_opts = ["-o", "StrictHostKeyChecking=no", "-o", "UserKnownHostsFile=/dev/null"]
}

resource "talos_machine_secrets" "config" {}

module "talos_node_1" {
  source = "./modules/talos_node"

  talos_config             = talos_machine_secrets.config
  cluster_name             = local.cluster_name
  node_type                = "controlplane"
  node_name                = "node-1"
  existing_cluster_node_ip = null
  bootstrap                = true

  providers = {
    docker = docker.machine_a
  }
}

module "talos_node_2" {
  source = "./modules/talos_node"

  talos_config             = talos_machine_secrets.config
  cluster_name             = local.cluster_name
  node_type                = "controlplane"
  node_name                = "node-2"
  existing_cluster_node_ip = module.talos_node_1.node_ip

  providers = {
    docker = docker.machine_a
  }
}

module "talos_node_3" {
  source = "./modules/talos_node"

  talos_config             = talos_machine_secrets.config
  cluster_name             = local.cluster_name
  node_type                = "controlplane"
  node_name                = "node-3"
  existing_cluster_node_ip = module.talos_node_1.node_ip

  providers = {
    docker = docker.machine_a
  }
}


module "talos_node_4" {
  source = "./modules/talos_node"

  talos_config             = talos_machine_secrets.config
  cluster_name             = local.cluster_name
  node_type                = "worker"
  node_name                = "node-4"
  existing_cluster_node_ip = module.talos_node_1.node_ip

  providers = {
    docker = docker.machine_a
  }
}

locals {
  nodes = [module.talos_node_1.node_ip, module.talos_node_2.node_ip, module.talos_node_3.node_ip, module.talos_node_4.node_ip]
}

data "talos_client_configuration" "this" {
  cluster_name         = local.cluster_name
  client_configuration = talos_machine_secrets.config.client_configuration
  nodes                = local.nodes
  endpoints            = local.nodes
}

resource "talos_cluster_kubeconfig" "this" {
  client_configuration = talos_machine_secrets.config.client_configuration
  node                 = module.talos_node_1.node_ip
  endpoint             = module.talos_node_1.node_ip
}

resource "local_file" "kubeconf" {
  content  = talos_cluster_kubeconfig.this.kubeconfig_raw
  filename = format("%s/../kube_conf", path.root)
}

resource "local_file" "talosconf" {
  content  = data.talos_client_configuration.this.talos_config
  filename = format("%s/../talosconfig", path.root)
}
