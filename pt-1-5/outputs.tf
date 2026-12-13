# =============================================================================
# outputs.tf
# Valors que Terraform mostra en acabar el "terraform apply".
# =============================================================================

# Instàncies públiques: ID, IP pública i IP privada de cadascuna.
output "public_instances" {
  description = "ID, IP pública i IP privada de les instàncies públiques"
  value = [
    for instance in aws_instance.public : {
      id         = instance.id
      public_ip  = instance.public_ip
      private_ip = instance.private_ip
    }
  ]
}

# Instàncies privades: ID, IP pública (buida, no en tenen) i IP privada.
output "private_instances" {
  description = "ID, IP pública i IP privada de les instàncies privades"
  value = [
    for instance in aws_instance.private : {
      id         = instance.id
      public_ip  = instance.public_ip
      private_ip = instance.private_ip
    }
  ]
}

# Llistes simples amb [*] (splat), útils per copiar ràpidament.
output "instance_ids" {
  description = "IDs de totes les instàncies (públiques i privades)"
  value       = concat(aws_instance.public[*].id, aws_instance.private[*].id)
}

output "instance_public_ips" {
  description = "IPs públiques de les instàncies públiques"
  value       = aws_instance.public[*].public_ip
}

output "instance_private_ips" {
  description = "IPs privades de totes les instàncies"
  value       = concat(aws_instance.public[*].private_ip, aws_instance.private[*].private_ip)
}

# Nom del bucket S3. Està protegit amb un condicional: si create_s3_bucket = false
# no s'accedeix a bucket[0] (donaria error) i es retorna un missatge.
output "s3_bucket_name" {
  description = "Nom del bucket S3 creat (si s'ha creat)"
  value       = var.create_s3_bucket ? aws_s3_bucket.bucket[0].bucket : "No s'ha creat cap bucket S3"
}
