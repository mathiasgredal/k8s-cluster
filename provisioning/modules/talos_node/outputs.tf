output "node_ip" {
  value       = data.tailscale_device.device.addresses[0]
  description = "The ip of the node"
}
