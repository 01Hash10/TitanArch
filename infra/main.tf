terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 4.0"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Escolha sua região
}

variable "db_password" {
  description = "Password for the RDS database."
  type        = string
  sensitive   = true
}

# 1. Rede (VPC) - Base para tudo
resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"
  enable_dns_support = true
  enable_dns_hostnames = true
  tags = {
    Name = "main_vpc"
  }
}

# Subnets em diferentes Zonas de Disponibilidade para alta disponibilidade
resource "aws_subnet" "private_a" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-east-1a"
  tags = {
    Name = "private-subnet-a"
  }
}

resource "aws_subnet" "private_b" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.2.0/24"
  availability_zone = "us-east-1b"
  tags = {
    Name = "private-subnet-b"
  }
}

resource "aws_subnet" "private_c" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.3.0/24"
  availability_zone = "us-east-1c"
  tags = {
    Name = "private-subnet-c"
  }
}

# Security Group para o MSK Cluster
resource "aws_security_group" "msk_sg" {
  name        = "msk-sg"
  description = "Allow traffic to MSK cluster"
  vpc_id      = aws_vpc.main.id

  # Permite tráfego de dentro da VPC. Em produção, seja mais restritivo.
  ingress {
    from_port = 0
    to_port   = 0
    protocol  = "-1"
    cidr_blocks = [aws_vpc.main.cidr_block]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "msk-sg"
  }
}

# (Aqui você adicionaria subnets, internet gateway, route tables, etc.)
# É uma boa prática modularizar a criação da VPC.

# 2. Banco de Dados - RDS com PostgreSQL
# A AWS suporta a extensão TimescaleDB no RDS, você precisa ativá-la.
resource "aws_db_instance" "default" {
  engine                    = "postgres"
  engine_version            = "14.4" # Verifique a versão suportada pelo TimescaleDB
  instance_class            = "db.t3.medium" # Comece pequeno e aumente conforme necessário
  allocated_storage         = 20
  db_name                      = "rfid_db"
  username                  = "user"
  password                  = var.db_password # Use variáveis seguras!
  skip_final_snapshot       = true
  # ... mais configurações de rede (vpc_security_group_ids, db_subnet_group_name)
}

# 3. Fila de Mensagens - Amazon MSK (Managed Kafka)
resource "aws_msk_cluster" "main" {
  cluster_name           = "rfid-cluster"
  kafka_version          = "2.8.1" # Escolha uma versão
  number_of_broker_nodes = 3       # Mínimo para alta disponibilidade

  broker_node_group_info {
    instance_type  = "kafka.m5.large"
    storage_info {
      ebs_storage_info {
        volume_size = 100
      }
    }
    client_subnets = [
      aws_subnet.private_a.id,
      aws_subnet.private_b.id,
      aws_subnet.private_c.id
    ] # Suas subnets privadas
    security_groups = [aws_security_group.msk_sg.id] # Security group do MSK
  }
  # ... mais configurações
}

# 4. Cache - ElastiCache for Redis
resource "aws_elasticache_cluster" "main" {
  cluster_id           = "redis-cache-cluster"
  engine               = "redis"
  node_type            = "cache.t2.micro"
  num_cache_nodes      = 1
  parameter_group_name = "default.redis7"
  # ... mais configurações de rede
}

# 5. Contêineres - ECS com Fargate
# Fargate é "serverless", você não gerencia servidores EC2.

# Repositório para as imagens Docker
resource "aws_ecr_repository" "ingestion_api" {
  name = "ingestion-api"
}
# (Crie um para cada serviço: worker, query-api)

# Cluster ECS
resource "aws_ecs_cluster" "main" {
  name = "main-cluster"
}

# Definição da Tarefa (o que rodar)
resource "aws_ecs_task_definition" "ingestion_api" {
  family                   = "ingestion-api"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = "256"  # 1/4 de vCPU
  memory                   = "512"  # 512MB
  execution_role_arn       = aws_iam_role.ecs_task_execution_role.arn
  task_role_arn            = aws_iam_role.ingestion_api_task_role.arn # Permissões para a aplicação

  container_definitions = jsonencode([
    {
      name      = "ingestion-api"
      image     = "${aws_ecr_repository.ingestion_api.repository_url}:latest"
      essential = true
      portMappings = [{
        containerPort = 8080
      }]
      # Passe as variáveis de ambiente aqui, buscando os endpoints dos outros recursos
      environment = [
        { name = "KAFKA_BROKER", value = aws_msk_cluster.main.bootstrap_brokers_sasl_iam }
        # ...
      ]
    }
  ])
}

# Serviço (como rodar e escalar)
resource "aws_ecs_service" "ingestion_api" {
  name            = "ingestion-api-service"
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.ingestion_api.arn
  launch_type     = "FARGATE"
  desired_count   = 2 # Comece com 2 instâncias para alta disponibilidade

  # ... configurações de rede e Load Balancer
  # ... políticas de Auto Scaling
}

# (Repita os recursos do ECS para os outros serviços)