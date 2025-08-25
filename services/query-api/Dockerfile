# --- Estágio 1: Builder ---
# Usamos uma imagem Node.js com Alpine.
# Inclui todas as ferramentas para instalar dependências e compilar o TypeScript.
FROM node:20-alpine AS builder

WORKDIR /app

# Copia os arquivos de dependência e instala TODAS (incluindo devDependencies como typescript).
COPY package.json package-lock.json ./
RUN npm install

# Copia o resto do código fonte, incluindo tsconfig.json.
COPY . .

# Executa o script de build definido no package.json ("tsc").
# Isso irá transpilar o código de src/ para dist/.
RUN npm run build

# --- Estágio 2: Final / Produção ---
# Começamos de novo com a mesma base para garantir a compatibilidade do Node.js.
FROM node:20-alpine

WORKDIR /app

# Copia os arquivos de dependência novamente.
COPY package.json package-lock.json ./

# Instala SOMENTE as dependências de produção. Isso mantém a imagem final menor e mais segura.
RUN npm install --only=production

# Copia o código JavaScript JÁ COMPILADO do estágio 'builder'.
COPY --from=builder /app/dist ./dist

# A imagem oficial do Node já vem com um usuário 'node' não-root. Vamos usá-lo.
USER node

# Expõe a porta que a nossa API vai usar.
EXPOSE 8081

# Comando para executar a aplicação a partir do código compilado.
CMD ["node", "dist/server.js"]