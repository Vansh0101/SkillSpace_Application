
variable "subscription_id" {
  description = "Azure subscription ID"
  type        = string
}

variable "resource_group_name" {
  description = "Assigned Azure resource group"
  type        = string
  default     = "RG-Birlasoft34"
}

variable "location" {
  description = "Azure deployment region"
  type        = string
  default     = "centralindia"
}

variable "project_name" {
  description = "Resource naming prefix"
  type        = string
  default     = "skillspace34"
}

variable "vm_size" {
  description = "Azure virtual machine size"
  type        = string
  default     = "Standard_B2ls_v2"
}

variable "admin_username" {
  description = "Linux VM administrator"
  type        = string
  default     = "azureuser"
}

variable "ssh_public_key" {
  description = "SSH public key for VM authentication"
  type        = string
}

variable "allowed_ssh_cidr" {
  description = "Approved SSH source IPv4 CIDR"
  type        = string

  validation {
    condition = (
      can(cidrnetmask(var.allowed_ssh_cidr)) &&
      try(tonumber(split("/", var.allowed_ssh_cidr)[1]) > 0, false)
    )
    error_message = "Provide a restricted IPv4 CIDR, not 0.0.0.0/0."
  }
}

variable "managed_identity_id" {
  description = "Trainer-provided managed identity resource ID"
  type        = string
}

variable "vnet_address_space" {
  description = "Virtual network address range"
  type        = list(string)
  default     = ["10.10.0.0/16"]
}

variable "subnet_address_prefixes" {
  description = "VM subnet address range"
  type        = list(string)
  default     = ["10.10.1.0/24"]
}
