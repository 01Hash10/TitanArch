import "dotenv/config";
import express, { Request, Response } from "express";
import { Pool } from "pg";
import { createClient } from "redis";

interface RfidReadHistory {
  reader_id: string;
  read_at: Date;
}

const app = express();
app.use(express.json());

// --- Conexoes ---
const pgPool = new Pool({
  connectionString: process.env.DATABASE_URL,
});

const redisClient = createClient({
  url: process.env.REDIS_URL,
});

redisClient.on("error", (err) => console.log("Redis Client Error", err));

app.get(
  "/api/tags/:tagId/history",
  async (req: Request<{ tagId: string }>, res: Response) => {
    const { tagId } = req.params;
    const cacheKey = `history:${tagId}`;

    try {
      // 1. Tenta buscar do cache (Redis)
      const cachedData = await redisClient.get(cacheKey);
      if (cachedData) {
        console.log(`HIT no cache para a tag: ${tagId}`);
        // O dado do Redis e uma string, entao precisamos fazer o parse
        return res.json(JSON.parse(cachedData));
      }

      // 2. Se nao encontrou no cache (MISS), busca no banco de dados
      console.log(`MISS no cache para a tag: ${tagId}. Buscando no DB...`);
      // Tipamos o resultado esperado da query com a nosso interface
      const { rows } = await pgPool.query<RfidReadHistory>(
        "SELECT reader_id, read_at FROM rfid_reads WHERE tag_id = $1 ORDER BY read_at DESC LIMIT 100",
        [tagId]
      );

      if (rows.length === 0) {
        return res
          .status(404)
          .json({ message: "Nenhum historico encontrado para esta tag." });
      }

      // 3. Salvo o resultado no cache com expiracao (ex: 60 segundos)
      // O `JSON.stringfy` converte o array de objetos para um string
      await redisClient.setEx(cacheKey, 60, JSON.stringify(rows));

      // 4. Retorna o resultado para o cliente
      return res.json(rows);
    } catch (error) {
      if (error instanceof Error) {
        console.error("Erro ao buscar historico da tag: ", error.message);
      } else {
        console.error("Um erro desconhecido ocorreu: ", error);
      }
      return res.status(500).json({ error: "Erro interno do servidor" });
    }
  }
);

// --- Inicializacao do Seridor ---
const startServer = async () => {
  try {
    await redisClient.connect();
    const PORT = process.env.PORT || 8081;
    app.listen(PORT, () => {
      console.log(`Query API rodando na porta ${PORT}`);
    });
  } catch (error) {
    console.error("Falha ao iniciar o servidor: ", error);
    process.exit(1);
  }
};

startServer();
