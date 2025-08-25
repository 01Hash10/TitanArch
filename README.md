# TitanArch: Arquitetura de Backend para Alta Escalabilidade

Este projeto é uma implementação de referência de uma arquitetura de backend robusta e escalável, projetada para suportar milhões de usuários e um alto volume de dados. Ele utiliza uma abordagem de microserviços e emprega tecnologias de ponta para garantir performance, resiliência e manutenibilidade.

A arquitetura é baseada em eventos e desacoplada, ideal para sistemas que precisam processar um grande fluxo de informações de forma assíncrona.

1.  **Ingestion API (`ingestion-api`)**: Um serviço de alta performance escrito em **Go**. Sua única responsabilidade é receber dados (ex: leituras de RFID, eventos, etc.), validar minimamente e publicá-los em um tópico no **Amazon MSK (Kafka)**. Essa abordagem garante que os dados sejam capturados rapidamente sem sobrecarregar o sistema de processamento.

2.  **Worker (`worker`)**: Outro serviço em **Go** que atua como um consumidor do cluster Kafka. Ele processa as mensagens em segundo plano, enriquece os dados se necessário e os persiste no banco de dados **PostgreSQL (com TimescaleDB)**.

3.  **Query API (`query-api`)**: Uma API escrita em **Node.js com TypeScript**, responsável por expor endpoints para consulta dos dados já processados. Ela pode utilizar o **ElastiCache (Redis)** como uma camada de cache para otimizar consultas frequentes e reduzir a carga no banco de dados.

### Componentes da Infraestrutura (AWS)

A infraestrutura é totalmente gerenciada como código usando **Terraform**.

- **Computação**: **Amazon ECS com Fargate** para orquestrar os contêineres Docker, eliminando a necessidade de gerenciar servidores.
- **Banco de Dados**: **Amazon RDS para PostgreSQL**, preparado para usar a extensão **TimescaleDB**, otimizada para dados de série temporal.
- **Fila de Mensagens**: **Amazon MSK (Managed Streaming for Kafka)** para um barramento de eventos durável e escalável.
- **Cache**: **Amazon ElastiCache for Redis** para caching de respostas e sessões.
- **Rede**: Uma **VPC** customizada com sub-redes públicas e privadas para garantir a segurança e o isolamento dos recursos.
- **CI/CD**: **AWS ECR** para armazenar as imagens Docker dos serviços.

## Estrutura do Projeto

```
.
├── infra/                  # Código Terraform para a infraestrutura na AWS
│   ├── main.tf
│   └── terraform.tfvars
├── services/               # Código-fonte dos microserviços
│   ├── ingestion-api/      # Serviço de ingestão de dados (Go)
│   ├── query-api/          # Serviço de consulta de dados (Node.js/TS)
│   └── worker/             # Serviço de processamento de dados (Go)
├── docker-compose.yml      # Orquestração dos serviços para ambiente local
└── README.md
```

## Como Começar

### Pré-requisitos

- [Docker](https://www.docker.com/get-started) e [Docker Compose](https://docs.docker.com/compose/install/)
- [Terraform](https://learn.hashicorp.com/tutorials/terraform/install-cli)
- [AWS CLI](https://aws.amazon.com/cli/) configurada com credenciais de acesso
- [Go](https://golang.org/doc/install)
- [Node.js](https://nodejs.org/en/download/)

### Executando Localmente

Para simular o ambiente na sua máquina local, você pode usar o Docker Compose:

```bash
docker-compose up -d --build
```

Este comando irá construir as imagens Docker para cada serviço e iniciá-los.

### Deploy na AWS

Para provisionar toda a infraestrutura na AWS, navegue até a pasta `infra` e execute os comandos do Terraform:

```bash
# 1. Navegue até o diretório de infraestrutura
cd infra

# 2. Inicialize o Terraform
terraform init

# 3. Crie um arquivo terraform.tfvars para suas variáveis
# Exemplo de terraform.tfvars:
# db_password = "uma-senha-muito-segura"

# 4. Planeje a implantação
terraform plan

# 5. Aplique a configuração para criar os recursos
terraform apply
```

> **Atenção**: A execução do `terraform apply` irá provisionar recursos na sua conta da AWS que podem gerar custos. Para remover todos os recursos, execute `terraform destroy`.
