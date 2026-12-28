
output "resource_group_name" {
  description = "Azure resource group name"
  value       = data.azurerm_resource_group.existing.name
}

output "vm_name" {
  description = "SkillSpace virtual machine name"
  value       = azurerm_linux_virtual_machine.main.name
}

output "vm_id" {
  description = "Azure virtual machine resource ID"
  value       = azurerm_linux_virtual_machine.main.id
}

output "public_ip_address" {
  description = "Static public IP address of the VM"
  value       = azurerm_public_ip.main.ip_address
}

output "private_ip_address" {
  description = "Private IP address of the VM"
  value       = azurerm_network_interface.main.private_ip_address
}

output "ssh_command" {
  description = "Command to connect to the Azure VM"
  value       = "ssh ${var.admin_username}@${azurerm_public_ip.main.ip_address}"
}

output "vnet_name" {
  description = "Virtual network name"
  value       = azurerm_virtual_network.main.name
}

output "nsg_name" {
  description = "Network security group name"
  value       = azurerm_network_security_group.main.name
}
