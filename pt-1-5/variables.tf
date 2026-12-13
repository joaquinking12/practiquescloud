# =============================================================================
# variables.tf
# Variables de configuració de la pràctica Pt1.5 (Cloud Computing - ASIX2).
# Totes tenen un valor per defecte, però es poden sobreescriure amb un fitxer
# terraform.tfvars o amb l'opció -var a la línia de comandes.
# =============================================================================

# Regió d'AWS on es desplegarà tota la infraestructura.
variable "region" {
  description = "Regió d'AWS on es crearan els recursos"
  type        = string
  default     = "us-east-1"
}

# Nom del projecte. S'utilitza als tags de tots els recursos i al nom del bucket S3.
variable "project_name" {
  description = "Nom del projecte (s'afegeix com a tag a tots els recursos)"
  type        = string
  default     = "pt-1-5"

  validation {
    condition     = can(regex("^[a-zA-Z0-9-]+$", var.project_name))
    error_message = "El nom del projecte només pot contenir lletres, números i guions (necessari per al nom del bucket S3)."
  }
}

# Nombre d'instàncies EC2 que es creen DINS de cada subxarxa.
variable "instance_count" {
  description = "Nombre d'instàncies per subxarxa"
  type        = number
  default     = 1
}

# Nombre de subxarxes de cada tipus (públiques i privades).
variable "subnet_count" {
  description = "Nombre de subxarxes per cada tipus (públiques i privades)"
  type        = number
  default     = 2
}

# Tipus d'instància EC2.
variable "instance_type" {
  description = "Tipus de la instància EC2"
  type        = string
  default     = "t3.micro"
}

# Identificador de l'AMI (imatge) d'AWS que faran servir les instàncies.
# IMPORTANT: l'AMI depèn de la regió. Aquesta és Amazon Linux 2023 (x86_64) a us-east-1;
# si canvieu de regió o l'AMI ja no existeix, busqueu-ne una de nova a la consola EC2.
variable "instance_ami" {
  description = "ID de l'AMI d'AWS per a les instàncies"
  type        = string
  default     = "ami-077b05da33b42e8ba"
}

# Si és true es crea el bucket S3; si és false no es crea.
variable "create_s3_bucket" {
  description = "Indica si s'ha de crear el bucket S3"
  type        = bool
  default     = true
}

# Xarxa de la VPC: 10.0.0.0 amb màscara 255.255.0.0 (/16).
variable "vpc_cidr" {
  description = "Bloc CIDR de la VPC"
  type        = string
  default     = "10.0.0.0/16"
}

# Xarxa des de la qual es permet la connexió SSH. Per defecte, totes.
# Recomanat: posar-hi la IP de casa o de l'institut, p. ex. "85.12.34.56/32".
variable "my_ip" {
  description = "Xarxa en notació CIDR des de la qual es permet SSH"
  type        = string
  default     = "0.0.0.0/0"
}
