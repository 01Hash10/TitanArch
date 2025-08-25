# --- Estágio 1: Builder ---
FROM golang:1.25-alpine AS builder

# Instala as dependências C necessárias para a biblioteca Kafka
RUN apk add --no-cache build-base librdkafka-dev

WORKDIR /app

COPY go.mod go.sum ./
# O 'go mod tidy' garante que o go.mod esteja limpo e correto.
RUN go mod tidy
# O 'go mod download' baixa as dependências listadas.
RUN go mod download

COPY . .

# O caminho do build pode ser diferente se você organizou o main.go em outra pasta
# Removemos CGO_ENABLED=0 para permitir a compilação da biblioteca Kafka
RUN GOOS=linux go build -tags musl -ldflags="-w -s" -o /main ./cmd/consumer

# --- Estágio 2: Final ---
FROM alpine:3.20

# Instala a biblioteca C 'librdkafka' na imagem final, pois o binário depende dela
RUN apk add --no-cache librdkafka


COPY --from=builder /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/
COPY --from=builder /main /main

RUN addgroup -S appgroup && adduser -S appuser -G appgroup
USER appuser

# O worker é um serviço de background, não precisa expor portas.

CMD ["/main"]