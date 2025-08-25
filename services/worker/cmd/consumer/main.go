// main.go
package main

import (
	"context"
	"encoding/json"
	"log"
	"os"
	"time"

	"github.com/confluentinc/confluent-kafka-go/v2/kafka"
	"github.com/jackc/pgx/v5/pgxpool"
)

type RfidRead struct {
	TagId     string `json:"tag_id"`
	ReaderId  string `json:"reader_id"`
	Timestamp int64  `json:"timestamp"`
}

func main() {
	// -- Configuracao do Banco de Dados com pgx ---

	dbURL := os.Getenv("DATABASE_URL")
	dbpool, err := pgxpool.New(context.Background(), dbURL)
	if err != nil {
		log.Fatalf("Nao foi possivel conectar ao banco de dados: %v", err)
	}
	defer dbpool.Close()
	log.Println("Conectado ao PostgreSQL")

	// --- COnfiguracao do Consumer Kafka ---
	kafkaBroker := os.Getenv("KAFKA_BROKER")
	kafkaTopic := os.Getenv("KAFKA_TOPIC")

	consumer, err := kafka.NewConsumer(&kafka.ConfigMap{
		"bootstrap.servers": kafkaBroker,
		"group.id":          "rfid-workers-group", // Nome do grupo de consumidores
		"auto.offset.reset": "earliest",
	})
	if err != nil {
		log.Fatalf("Falha ao criar consumer Kafka: %s", err)
	}
	defer consumer.Close()

	consumer.SubscribeTopics([]string{kafkaTopic}, nil)

	// --- Loop de Processamento ---

	log.Println("Worker iniciado, aguardando mensagens...")
	for {
		msg, err := consumer.ReadMessage(time.Second * 5) //Espera por uma mensagem
		if err == nil {
			var read RfidRead
			if err := json.Unmarshal(msg.Value, &read); err != nil {
				log.Printf("Erro ao deserializar mensagem: %v", err)
				continue
			}

			log.Printf("Processando Tag: %s, Reader: %s", read.TagId, read.ReaderId)

			// Logica de insercao no banco de dados
			// Idealmente, seria uma insercao em lote (batch insert)

			_, err := dbpool.Exec(context.Background(),
				"INSERT INTO rfid_reads (tag_id, reader_id, read_at) VALUES ($1, $2, to_timestamp($3))",
				read.TagId, read.ReaderId, read.Timestamp,
			)
			if err != nil {
				log.Printf("Erro ao inseirir no banco de dados: %v", err)
			}
		} else if !err.(kafka.Error).IsTimeout() {
			log.Printf("Erro no consumer: %v (%v)\n", err, msg)
		}
	}

}
