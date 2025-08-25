# --- Estágio 1: Builder ---
# Usamos uma imagem com o compilador Go para construir nosso binário.
# A tag -alpine resulta em uma imagem menor.
FROM golang:1.25-alpine AS builder

# Instala as dependências C necessárias para a biblioteca Kafka
RUN apk add --no-cache build-base librdkafka-dev

# Define o diretório de trabalho dentro do contêiner
WORKDIR /app

# Copia os arquivos de gerenciamento de dependências primeiro
# Isso aproveita o cache do Docker. As dependências só serão baixadas novamente se go.mod/go.sum mudar.
COPY go.mod go.sum ./
# O 'go mod tidy' garante que o go.mod esteja limpo e correto.
RUN go mod tidy
# O 'go mod download' baixa as dependências listadas.
RUN go mod download

# Copia o resto do código fonte da nossa aplicação
COPY . .

# Compila a aplicação.
# CGO_ENABLED=0 cria um binário estático, que não depende de bibliotecas C.
# -ldflags="-w -s" remove informações de debug, diminuindo o tamanho do binário.
# Removemos CGO_ENABLED=0 para permitir a compilação da biblioteca Kafka
RUN GOOS=linux go build -tags musl -ldflags="-w -s" -o /main ./cmd/server

# --- Estágio 2: Final ---
# Começamos com uma imagem Alpine, que é extremamente leve.
FROM alpine:3.20

# Instala a biblioteca C 'librdkafka' na imagem final, pois o binário depende dela
RUN apk add --no-cache librdkafka

# Copia os certificados CA para que nossa aplicação possa fazer conexões HTTPS seguras, se necessário.
COPY --from=builder /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/

# Copia APENAS o binário compilado do estágio 'builder'.
COPY --from=builder /main /main

# Cria um usuário e grupo não-root para rodar a aplicação com mais segurança.
RUN addgroup -S appgroup && adduser -S appuser -G appgroup

# Muda para o usuário não-root.
USER appuser

# Expõe a porta que a nossa API vai usar.
EXPOSE 8080

# Comando para executar a aplicação quando o contêiner iniciar.
CMD ["/main"]