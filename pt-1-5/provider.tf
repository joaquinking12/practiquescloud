# =============================================================================
# provider.tf
# Configuració de Terraform i del proveïdor d'AWS.
# =============================================================================

# Versions mínimes de Terraform i del proveïdor d'AWS.
terraform {
  required_version = ">= 1.3.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# Proveïdor d'AWS: la regió s'agafa de la variable "region".
provider "aws" {
  region = var.region
}
