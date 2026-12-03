
output "adresses_publiques" {
  value = { for k, ip in azurerm_public_ip.web : k => ip.ip_address }
}

output "commandes_ssh" {
  value = { for k, ip in azurerm_public_ip.web : k => "ssh ${var.utilisateur_admin}@${ip.ip_address}" }
}
