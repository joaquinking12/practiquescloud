# =============================================================================
# main.tf
# Recursos principals de la pràctica Pt1.5:
# VPC, subxarxes, Internet Gateway, rutes, Security Group, EC2 i bucket S3.
# =============================================================================

# -----------------------------------------------------------------------------
# DADES
# -----------------------------------------------------------------------------

# Obté la llista de zones de disponibilitat de la regió, per repartir-hi les
# subxarxes (així no hem d'escriure "us-east-1a", "us-east-1b"... a mà).
data "aws_availability_zones" "available" {
  state = "available"
}

# -----------------------------------------------------------------------------
# PAS 2: XARXA I SUBXARXES
# -----------------------------------------------------------------------------

# VPC principal amb el CIDR de la variable vpc_cidr (10.0.0.0/16).
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name    = "${var.project_name}-vpc"
    Project = var.project_name
  }
}

# Subxarxes PÚBLIQUES (tantes com indiqui subnet_count).
# cidrsubnet(10.0.0.0/16, 8, i) genera 10.0.0.0/24, 10.0.1.0/24, ...
# Les instàncies que s'hi creïn reben IP pública automàticament.
resource "aws_subnet" "public" {
  count = var.subnet_count

  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, count.index)
  availability_zone       = data.aws_availability_zones.available.names[count.index % length(data.aws_availability_zones.available.names)]
  map_public_ip_on_launch = true

  tags = {
    Name    = "${var.project_name}-public-subnet-${count.index + 1}"
    Project = var.project_name
    Type    = "public"
  }
}

# Subxarxes PRIVADES (tantes com indiqui subnet_count).
# Es desplaça l'índex amb + subnet_count perquè els CIDR no se solapin amb
# les públiques: 10.0.2.0/24, 10.0.3.0/24, ...
resource "aws_subnet" "private" {
  count = var.subnet_count

  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, count.index + var.subnet_count)
  availability_zone       = data.aws_availability_zones.available.names[count.index % length(data.aws_availability_zones.available.names)]
  map_public_ip_on_launch = false

  tags = {
    Name    = "${var.project_name}-private-subnet-${count.index + 1}"
    Project = var.project_name
    Type    = "private"
  }
}

# Internet Gateway: dona sortida a Internet a la VPC.
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name    = "${var.project_name}-igw"
    Project = var.project_name
  }
}

# Taula de rutes pública: tot el tràfic (0.0.0.0/0) surt per l'Internet Gateway.
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = {
    Name    = "${var.project_name}-public-rt"
    Project = var.project_name
  }
}

# Associa la taula de rutes pública a cadascuna de les subxarxes públiques.
# Les privades es queden amb la taula per defecte de la VPC (sense Internet).
resource "aws_route_table_association" "public" {
  count = var.subnet_count

  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

# -----------------------------------------------------------------------------
# PAS 3: SECURITY GROUP I INSTÀNCIES EC2
# -----------------------------------------------------------------------------

# Security Group de les instàncies:
#  - HTTP (80) des de qualsevol IP
#  - SSH (22) només des de var.my_ip
#  - ICMP (ping) només des de dins de la VPC
#  - Sortida: tot el tràfic cap a qualsevol IP
resource "aws_security_group" "web" {
  name        = "${var.project_name}-sg"
  description = "HTTP public, SSH des de my_ip, ICMP intern i egress total"
  vpc_id      = aws_vpc.main.id

  # Entrada HTTP des de qualsevol lloc.
  ingress {
    description = "HTTP des de qualsevol IP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Entrada SSH només des de la xarxa indicada a my_ip.
  ingress {
    description = "SSH nomes des de my_ip"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.my_ip]
  }

  # Entrada ICMP (tots els tipus) només des de la xarxa interna de la VPC.
  ingress {
    description = "ICMP nomes des de la VPC"
    from_port   = -1
    to_port     = -1
    protocol    = "icmp"
    cidr_blocks = [var.vpc_cidr]
  }

  # Sortida: es permet tot el tràfic cap a qualsevol IP.
  egress {
    description = "Tot el trafic de sortida"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name    = "${var.project_name}-sg"
    Project = var.project_name
  }
}

# Instàncies PÚBLIQUES: instance_count instàncies per cada subxarxa pública.
# Total = subnet_count * instance_count.
# floor(count.index / instance_count) indica a quina subxarxa va cada instància
# (amb instance_count = 2: instàncies 0,1 -> subxarxa 0; instàncies 2,3 -> subxarxa 1).
resource "aws_instance" "public" {
  count = var.subnet_count * var.instance_count

  ami                         = var.instance_ami
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.public[floor(count.index / var.instance_count)].id
  vpc_security_group_ids      = [aws_security_group.web.id]
  associate_public_ip_address = true

  # La instància pública necessita l'IGW i la ruta per tenir sortida a Internet.
  depends_on = [
    aws_internet_gateway.igw,
    aws_route_table_association.public
  ]

  tags = {
    Name    = "${var.project_name}-public-ec2-${count.index + 1}"
    Project = var.project_name
    Type    = "public"
  }
}

# Instàncies PRIVADES: instance_count instàncies per cada subxarxa privada.
# No reben IP pública (només són accessibles des de dins de la VPC).
resource "aws_instance" "private" {
  count = var.subnet_count * var.instance_count

  ami                         = var.instance_ami
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.private[floor(count.index / var.instance_count)].id
  vpc_security_group_ids      = [aws_security_group.web.id]
  associate_public_ip_address = false

  tags = {
    Name    = "${var.project_name}-private-ec2-${count.index + 1}"
    Project = var.project_name
    Type    = "private"
  }
}

# -----------------------------------------------------------------------------
# PAS 4: BUCKET S3 CONDICIONAL
# -----------------------------------------------------------------------------

# Bucket S3 que només es crea si create_s3_bucket = true (count 1 o 0).
# El nom porta el nom del projecte en minúscules (AWS no admet majúscules)
# i bucket_prefix hi afegeix un sufix aleatori perquè sigui únic a tot AWS.
resource "aws_s3_bucket" "bucket" {
  count = var.create_s3_bucket ? 1 : 0

  bucket_prefix = "${lower(var.project_name)}-bucket-"
  force_destroy = true

  tags = {
    Name    = "${lower(var.project_name)}-bucket"
    Project = var.project_name
  }
}
