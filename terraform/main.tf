
data "azurerm_resource_group" "existing" {
  name = var.resource_group_name
}

locals {
  common_tags = {
    Project     = "SkillSpace"
    Environment = "Capstone"
    ManagedBy   = "Terraform"
  }
}
