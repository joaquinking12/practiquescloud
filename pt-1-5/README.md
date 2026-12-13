# Pràctica Pt1.5 – Infraestructura AWS amb Terraform

**Mòdul:** OPT Cloud Computing · **Grup:** ASIX2 · **Curs:** 2026-2027
**Institut:** INS Provençana · **Professors:** Pedro Durán i Joan Muñoz
**Alumne:** Joaquim Richard Poma Mamani

---

## 1. Objectiu de l'exercici

Desplegar amb **Terraform** una infraestructura a AWS formada per:

- Una **VPC** (`10.0.0.0/16`) amb **2 subxarxes públiques** i **2 subxarxes privades** creades amb `count`.
- Un **Internet Gateway** amb una **taula de rutes** associada a les subxarxes públiques.
- Un **Security Group** amb HTTP obert, SSH restringit, ICMP només intern i sortida total.
- **Instàncies EC2** públiques i privades creades amb `count` i repartides per les subxarxes.
- Un **bucket S3 condicional** (només es crea si `create_s3_bucket = true`).
- **Outputs** amb els IDs i les IPs de les instàncies i el nom del bucket.

![Diagrama de la infraestructura](assets/00-diagrama-infraestructura.svg)

---

## 2. Estructura de fitxers

```
pt-1-5/
├── assets/          # Diagrama, captures de VS Code i de la consola d'AWS
├── README.md        # Aquest document
├── main.tf          # Recursos: VPC, subxarxes, IGW, rutes, SG, EC2 i S3
├── variables.tf     # Les 9 variables de l'exercici
├── outputs.tf       # Sortides: IDs, IPs i nom del bucket
└── provider.tf      # Proveïdor AWS (region = var.region)
```

---

## 3. Variables (`variables.tf`)

| Variable | Tipus | Valor per defecte | Descripció |
|---|---|---|---|
| `region` | string | `us-east-1` | Regió d'AWS |
| `project_name` | string | `pt-1-5` | Nom del projecte (tags i nom del bucket) |
| `instance_count` | number | `1` | Instàncies per subxarxa |
| `subnet_count` | number | `2` | Subxarxes de cada tipus (públiques i privades) |
| `instance_type` | string | `t3.micro` | Tipus d'instància |
| `instance_ami` | string | `ami-077b05da33b42e8ba` | AMI d'Amazon Linux 2023 a us-east-1 |
| `create_s3_bucket` | bool | `true` | Crea o no el bucket S3 |
| `vpc_cidr` | string | `10.0.0.0/16` | CIDR de la VPC (10.0.0.0 / 255.255.0.0) |
| `my_ip` | string | `0.0.0.0/0` | Xarxa des de la qual es permet SSH |

---

## 4. Explicació dels recursos (`main.tf`)

### Pas 1 – Configuració inicial
- `provider.tf` defineix el proveïdor `aws` amb `region = var.region`.
- `variables.tf` conté les 9 variables amb el seu tipus i el seu valor per defecte.

### Pas 2 – Xarxa i subxarxes
- **`aws_vpc.main`**: VPC amb `cidr_block = var.vpc_cidr`.
- **`aws_subnet.public`** i **`aws_subnet.private`**: totes dues amb `count = var.subnet_count`.
  Els CIDR es calculen amb `cidrsubnet()` perquè **no se solapin**:

  | Subxarxa | Càlcul | CIDR |
  |---|---|---|
  | Pública 1 | `cidrsubnet(vpc_cidr, 8, 0)` | 10.0.0.0/24 |
  | Pública 2 | `cidrsubnet(vpc_cidr, 8, 1)` | 10.0.1.0/24 |
  | Privada 1 | `cidrsubnet(vpc_cidr, 8, 0 + subnet_count)` | 10.0.2.0/24 |
  | Privada 2 | `cidrsubnet(vpc_cidr, 8, 1 + subnet_count)` | 10.0.3.0/24 |

  Les subxarxes es reparteixen entre zones de disponibilitat amb el *data source* `aws_availability_zones`.
- **`aws_internet_gateway.igw`**: connecta la VPC a Internet.
- **`aws_route_table.public`**: ruta `0.0.0.0/0` cap a l'IGW.
- **`aws_route_table_association.public`**: associa la taula de rutes a cada subxarxa pública. Les privades no tenen sortida a Internet.

### Pas 3 – Security Group i instàncies EC2
- **`aws_security_group.web`**:

  | Regla | Port | Protocol | Origen / destí |
  |---|---|---|---|
  | Entrada HTTP | 80 | tcp | `0.0.0.0/0` |
  | Entrada SSH | 22 | tcp | `var.my_ip` |
  | Entrada ICMP | tots | icmp | `var.vpc_cidr` (només la VPC) |
  | Sortida | tots | -1 | `0.0.0.0/0` |

- **`aws_instance.public`** i **`aws_instance.private`**: `count = var.subnet_count * var.instance_count`.
  Cada instància va a la subxarxa `floor(count.index / var.instance_count)`, de manera que a cada subxarxa n'hi ha `instance_count`.
  Les públiques tenen `associate_public_ip_address = true` i les privades `false`.

### Pas 4 – Bucket S3 condicional
- **`aws_s3_bucket.bucket`** amb `count = var.create_s3_bucket ? 1 : 0`.
- El nom es genera amb `bucket_prefix = "${lower(var.project_name)}-bucket-"` (en minúscules, tal com exigeix AWS). AWS hi afegeix un sufix únic.

### Pas 5 – Outputs (`outputs.tf`)
- `public_instances` i `private_instances`: llista de `{id, public_ip, private_ip}` de cada instància, amb una expressió `for`.
- `instance_ids`, `instance_public_ips` i `instance_private_ips`: llistes simples fetes amb `[*]`.
- `s3_bucket_name`: protegit amb `var.create_s3_bucket ? aws_s3_bucket.bucket[0].bucket : "..."`, de manera que **no falla** si el bucket no s'ha creat.

### Requisits addicionals
- **Tags**: tots els recursos que admeten tags porten `Project = var.project_name` i un `Name`.
- **Comentaris**: cada recurs i cada variable té un comentari explicatiu.
- **`depends_on`**: les instàncies públiques depenen de l'Internet Gateway i de les associacions de rutes, perquè quan arrenquin ja tinguin sortida a Internet.

---

## 5. Instruccions pas a pas

### Requisits previs
- Terraform >= 1.3 i AWS CLI v2 instal·lats.
- Credencials d'AWS Academy (*AWS Details* → *AWS CLI*) copiades a `~/.aws/credentials`.
  **No s'han de pujar mai a GitHub.**

### Desplegament
```bash
cd pt-1-5

# 1. Descarregar el proveïdor d'AWS
terraform init

# 2. Formatar i validar la sintaxi
terraform fmt
terraform validate

# 3. Veure què es crearà
terraform plan -out=tfplan

# 4. Crear la infraestructura
terraform apply tfplan

# (Opcional) Restringir l'SSH a la IP de casa / institut i no crear el bucket
export TF_VAR_my_ip="$(curl -s https://checkip.amazonaws.com)/32"
export TF_VAR_create_s3_bucket=false
terraform apply

# 5. Consultar les sortides
terraform output
```

### Eliminar-ho tot en acabar
```bash
terraform destroy
```

---

## 6. Captures de l'execució

### 6.1 Codi a Visual Studio Code

`variables.tf` amb les 9 variables:
![variables.tf a VS Code](assets/09-codi-variables-tf.png)

`outputs.tf`:
![outputs.tf a VS Code](assets/10-codi-outputs-tf.png)

### 6.2 Terraform des del terminal de VS Code

#### `terraform init`
![terraform init](assets/01-terraform-init.png)

#### `terraform fmt -check` i `terraform validate`
![terraform validate](assets/02-terraform-validate.png)

#### `terraform plan`
Un cop desplegada la infraestructura, el `plan` confirma que la infraestructura real coincideix amb el codi (*No changes*).
L'SSH s'ha restringit a la meva IP pública amb `TF_VAR_my_ip` (vegeu l'apartat 5).
![terraform plan](assets/03-terraform-plan.png)

#### `terraform apply` i outputs
![terraform apply](assets/04-terraform-apply.png)

#### `terraform state list` – 15 recursos
![terraform state list](assets/05-terraform-state-list.png)

#### `terraform output`
IDs i IPs de totes les instàncies. Les privades no tenen IP pública. El nom del bucket està protegit quan `create_s3_bucket = false`.
![terraform output](assets/06-terraform-output.png)

### 6.3 Verificació a la consola d'AWS

#### VPC `pt-1-5-vpc` (10.0.0.0/16)
![VPC](assets/aws-01-vpc.png)

#### Mapa de recursos de la VPC
Les 4 subxarxes repartides en dues zones, la taula de rutes pública i l'Internet Gateway.
![Mapa de recursos](assets/aws-02-vpc-mapa-recursos.png)

#### Subxarxes
Públiques: 10.0.0.0/24 i 10.0.1.0/24. Privades: 10.0.2.0/24 i 10.0.3.0/24. Sense solapament.
![Subxarxes](assets/aws-03-subxarxes.png)

#### Internet Gateway
Connectat (*Attached*) a la VPC i amb els tags `Name` i `Project`.
![Internet Gateway](assets/aws-04-internet-gateway.png)

#### Taula de rutes pública
Ruta `0.0.0.0/0` cap a l'Internet Gateway:
![Rutes](assets/aws-05-taula-rutes.png)

Associada només a les dues subxarxes públiques. Les privades fan servir la taula principal, sense sortida a Internet:
![Associacions de la taula de rutes](assets/aws-06-taula-rutes-associacions.png)

#### Security Group `pt-1-5-sg`
Regles d'entrada: SSH només des de la meva IP (ocultada a la captura), ICMP només des de la VPC i HTTP des de qualsevol lloc.
![Regles d'entrada](assets/aws-07-security-group-entrada.png)

Regla de sortida: tot el tràfic cap a `0.0.0.0/0`.
![Regles de sortida](assets/aws-08-security-group-sortida.png)

#### Instàncies EC2
4 instàncies `t3.micro` en execució, una per subxarxa.
![Instàncies](assets/aws-09-instancies.png)

Instància pública (amb IP pública, a `pt-1-5-public-subnet-1`):
![Instància pública](assets/aws-10-instancia-publica.png)

Instància privada (sense IP pública, a `pt-1-5-private-subnet-1`):
![Instància privada](assets/aws-11-instancia-privada.png)

---

## 7. Incidència: bucket S3 a AWS Academy

Amb `create_s3_bucket = true`, Terraform **crea el bucket correctament**, però després el proveïdor d'AWS intenta llegir-ne la configuració *Object Lock* (`s3:GetBucketObjectLockConfiguration`). El compte d'**AWS Academy** ho té prohibit amb una *Service Control Policy* (SCP) de l'organització, i Terraform acaba amb un error `AccessDenied`:

![Error S3 a AWS Academy](assets/07-s3-error-academy.png)

S'ha comprovat que:
- Passa amb **totes** les versions del proveïdor (4.x, 5.x i 6.x) i a **totes** les regions (us-east-1 i us-west-2). Per tant, és una restricció del compte d'Academy, no un error del codi.
- El bucket **sí que es crea a AWS** amb el nom `pt-1-5-bucket-...` (nom del projecte en minúscules):

![Bucket creat (AWS CLI)](assets/08-s3-bucket-creat.png)

![Bucket creat (consola S3)](assets/aws-12-s3-bucket.png)

Per deixar l'entorn en un estat net, el bucket s'ha tret de l'estat (`terraform state rm`), s'ha esborrat i la infraestructura es manté amb `create_s3_bucket = false`. Així també es comprova que el condicional funciona: no es crea cap bucket i l'output `s3_bucket_name` no falla.

En un compte d'AWS normal (sense aquesta SCP), `terraform apply` amb `create_s3_bucket = true` funciona sense canviar res del codi.

---

## 8. Checklist de la rúbrica

| # | Criteri | Com es compleix |
|---|---|---|
| 1 | Estructura i `provider.tf` | 5 fitxers a `pt-1-5/`, `region = var.region` |
| 2 | `variables.tf` | 9 variables amb tipus i valors per defecte (`t3.micro`, `bool`, `10.0.0.0/16`, `0.0.0.0/0`) |
| 3 | VPC i subxarxes | `var.vpc_cidr`, 2+2 subxarxes amb `count = var.subnet_count`, CIDR sense solapament |
| 4 | IGW i rutes | `aws_internet_gateway` + `aws_route_table` (0.0.0.0/0) + `aws_route_table_association` |
| 5 | Security Group | HTTP 0.0.0.0/0, SSH `var.my_ip`, ICMP `var.vpc_cidr`, egress -1 |
| 6 | Instàncies EC2 | `count` amb `instance_count` i `subnet_count`, repartides, IP pública només a les públiques |
| 7 | S3 condicional | `count = var.create_s3_bucket ? 1 : 0`, nom amb `lower(var.project_name)` |
| 8 | Outputs | IDs i IPs amb `for` i `[*]`, nom del bucket protegit |
| 9 | Bones pràctiques | Tags `Project`, comentaris a tot arreu, `depends_on`, README |
