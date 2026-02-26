output "server_ip" {
  description = "Public IPv4 address of the BearLink server"
  value       = hcloud_server.bearlink.ipv4_address
}

output "server_id" {
  description = "Hetzner server ID"
  value       = hcloud_server.bearlink.id
}

output "ssh_command" {
  description = "SSH command to connect to the server"
  value       = "ssh root@${hcloud_server.bearlink.ipv4_address}"
}
