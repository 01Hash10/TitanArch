// main.go
package main

import (
	"encoding/json"
	"log"
	"os"

	"github.com/confluentinc/confluent-kafka-go/v2/kafka"
	"github.com/gofiber/fiber/v2"
)

type RfidRead struct {
	TagID     string `json:"tag_id"`
	ReaderId  string `json:"reader_id"`
	Timestamp int64  `json:"timestamp"`
}

func main() {
	// --- Configuracao do Producer Kafka ---
	kafkaBroker := os.Getenv("KAFKA_BROKER")
	kafkaTopic := os.Getenv("KAFKA_TOPIC")

	producer, err := kafka.NewProducer(&kafka.ConfigMap{"bootstrap.servers": kafkaBroker})
	if err != nil {
		log.Fatalf("Falha ao criar producer Kafka: %s", err)
	}
	defer producer.Close()

	// Goroutine para lidar com relatórios de entrega de forma assincrona

	go func() {
		for e := range producer.Events() {
			switch ev := e.(type) {
			case *kafka.Message:
				if ev.TopicPartition.Error != nil {
					log.Printf("Falha na entrega: %v\n", ev.TopicPartition)
				}
			}
		}
	}()

	// --- Configuracao do Servidor Web com Fiber ---
	app := fiber.New()

	app.Post("/ingest", func(c *fiber.Ctx) error {
		// 1. Recebe e valida o corpo da requisicao
		var read RfidRead
		if err := c.BodyParser(&read); err != nil {
			return c.Status(fiber.StatusInternalServerError).JSON(fiber.Map{"error": "corpo da requisicao invalido"})
		}

		// 2. Converte a struct para JSON para envar ao Kafka
		jsonData, err := json.Marshal(read)
		if err != nil {
			return c.Status(fiber.StatusInternalServerError).JSON(fiber.Map{"error": "falha ao serializar dados"})
		}

		// 3. Produz a mensagem no Kafka (de forma assincrona)
		producer.Produce(&kafka.Message{
			TopicPartition: kafka.TopicPartition{Topic: &kafkaTopic, Partition: kafka.PartitionAny},
			Value:          jsonData,
		}, nil)

		// 4. Retorna imediatamente para o cliente
		return c.SendStatus(fiber.StatusAccepted)
	})

	log.Fatal(app.Listen(":8080"))
}
