variable "talos_config" {
  description = "Cluster secrets"
  type        = any
}

variable "cluster_name" {
  description = "Name of the cluster"
  type        = string
}

variable "node_name" {
  description = "Name of the node (DO NOT USE UNDERSCORES!!!)"
  type        = string
}

variable "node_type" {
  description = "The type of node"
  type        = string
  validation {
    condition     = contains(["controlplane", "worker"], var.node_type)
    error_message = "Allowed values are \"controlplane\" or \"worker\"."
  }
}


variable "bootstrap" {
  description = "Whether to bootstrap the node"
  type        = bool
  default     = false
}

variable "existing_cluster_node_ip" {
  description = "The ip of an existing cluster node"
  type        = string
}

