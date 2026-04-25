#!/bin/bash
# n8n Memory Agent Setup Script

set -e

echo "========================================"
echo "  n8n Memory Agent Setup"
echo "========================================"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check prerequisites
check_prereqs() {
    echo -e "\n${YELLOW}Checking prerequisites...${NC}"

    if ! command -v docker &> /dev/null; then
        echo -e "${RED}Docker is not installed. Please install Docker first.${NC}"
        exit 1
    fi
    echo -e "${GREEN}✓ Docker found${NC}"

    if ! command -v psql &> /dev/null; then
        echo -e "${YELLOW}⚠ PostgreSQL client not found (optional for remote DB)${NC}"
    else
        echo -e "${GREEN}✓ PostgreSQL client found${NC}"
    fi
}

# Setup environment file
setup_env() {
    echo -e "\n${YELLOW}Setting up environment file...${NC}"

    if [ -f .env ]; then
        echo -e "${YELLOW}⚠ .env already exists. Skipping...${NC}"
    else
        cat > .env << 'EOF'
# ===========================================
# n8n Memory Agent - Environment Configuration
# ===========================================

# Telegram Bot Configuration
TELEGRAM_BOT_TOKEN=your_telegram_bot_token_here

# OpenRouter (LLM Provider)
OPENROUTER_API_KEY=your_openrouter_api_key_here

# PostgreSQL Database
POSTGRES_HOST=localhost
POSTGRES_PORT=5432
POSTGRES_DB=n8n_memory
POSTGRES_USER=n8n_user
POSTGRES_PASSWORD=your_secure_password_here

# Zep Memory (Optional - leave empty if not using)
ZEP_API_KEY=
ZEP_API_URL=https://api.getzep.com

# User Graph API (Optional - leave empty if not using)
USER_GRAPH_API=http://localhost:3001
CONTEXT_WINDOW_API=http://localhost:3002

# n8n Configuration
N8N_BASIC_AUTH_ACTIVE=true
N8N_BASIC_AUTH_USER=admin
N8N_BASIC_AUTH_PASSWORD=your_n8n_password
N8N_HOST=localhost
N8N_PROTOCOL=http
WEBHOOK_URL=http://localhost:5678
EOF
        echo -e "${GREEN}✓ Created .env file${NC}"
        echo -e "${YELLOW}⚠ Please edit .env with your actual credentials${NC}"
    fi
}

# Setup PostgreSQL
setup_postgres() {
    echo -e "\n${YELLOW}Setting up PostgreSQL...${NC}"

    # Create database and user
    psql -U postgres << 'EOF'
-- Create user if not exists
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'n8n_user') THEN
        CREATE USER n8n_user WITH PASSWORD 'your_secure_password';
    END IF;
END
$$;

-- Create database
SELECT 'CREATE DATABASE n8n_memory'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'n8n_memory')\gexec

-- Grant privileges
GRANT ALL PRIVILEGES ON DATABASE n8n_memory TO n8n_user;

-- Connect to database and create schema
\c n8n_memory
GRANT ALL ON SCHEMA public TO n8n_user;

-- Create chat_history table
CREATE TABLE IF NOT EXISTS chat_history (
    id SERIAL PRIMARY KEY,
    user_id VARCHAR(255) NOT NULL,
    role VARCHAR(50) NOT NULL CHECK (role IN ('user', 'assistant', 'system')),
    content TEXT NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create indexes
CREATE INDEX IF NOT EXISTS idx_chat_user_id ON chat_history(user_id);
CREATE INDEX IF NOT EXISTS idx_chat_created_at ON chat_history(created_at);
CREATE INDEX IF NOT EXISTS idx_chat_user_created ON chat_history(user_id, created_at DESC);
EOF

    echo -e "${GREEN}✓ PostgreSQL setup complete${NC}"
}

# Setup Docker
setup_docker() {
    echo -e "\n${YELLOW}Setting up Docker containers...${NC}"

    cat > docker-compose.yml << 'EOF'
version: '3.8'

services:
  # PostgreSQL Database
  postgres:
    image: postgres:15-alpine
    container_name: n8n-memory-postgres
    restart: unless-stopped
    environment:
      POSTGRES_DB: n8n_memory
      POSTGRES_USER: n8n_user
      POSTGRES_PASSWORD: your_secure_password
    volumes:
      - postgres_data:/var/lib/postgresql/data
      - ./scripts/init-db.sql:/docker-entrypoint-initdb.d/init.sql
    ports:
      - "5432:5432"
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U n8n_user -d n8n_memory"]
      interval: 10s
      timeout: 5s
      retries: 5

  # n8n Workflow Engine
  n8n:
    image: n8nio/n8n:latest
    container_name: n8n-memory
    restart: unless-stopped
    ports:
      - "5678:5678"
    environment:
      - N8N_BASIC_AUTH_ACTIVE=true
      - N8N_BASIC_AUTH_USER=admin
      - N8N_BASIC_AUTH_PASSWORD=your_n8n_password
      - N8N_HOST=localhost
      - N8N_PROTOCOL=http
      - WEBHOOK_URL=http://localhost:5678
      - DB_TYPE=postgresdb
      - DB_POSTGRES_HOST=postgres
      - DB_POSTGRES_PORT=5432
      - DB_POSTGRES_DATABASE=n8n_memory
      - DB_POSTGRES_USER=n8n_user
      - DB_POSTGRES_PASSWORD=your_secure_password
    volumes:
      - n8n_data:/home/node/.n8n
      - ./workflows:/home/node/workflows
    depends_on:
      postgres:
        condition: service_healthy

volumes:
  postgres_data:
    driver: local
  n8n_data:
    driver: local
EOF

    echo -e "${GREEN}✓ Created docker-compose.yml${NC}"
}

# Main setup
main() {
    check_prereqs
    setup_env

    echo -e "\n${YELLOW}Select setup option:${NC}"
    echo "1. Full setup (Docker + PostgreSQL)"
    echo "2. Docker only"
    echo "3. PostgreSQL only"
    echo "4. Skip (manual setup)"

    read -p "Enter option [1-4]: " option

    case $option in
        1)
            setup_postgres
            setup_docker
            echo -e "\n${GREEN}Starting Docker containers...${NC}"
            docker-compose up -d
            ;;
        2)
            setup_docker
            echo -e "\n${GREEN}Starting Docker containers...${NC}"
            docker-compose up -d
            ;;
        3)
            setup_postgres
            ;;
        4)
            echo -e "\n${YELLOW}Skipping automated setup.${NC}"
            ;;
        *)
            echo -e "\n${RED}Invalid option. Exiting.${NC}"
            exit 1
            ;;
    esac

    echo -e "\n========================================"
    echo -e "${GREEN}Setup complete!${NC}"
    echo "========================================"
    echo ""
    echo "Next steps:"
    echo "1. Edit .env with your actual credentials"
    echo "2. Start services: docker-compose up -d"
    echo "3. Open n8n: http://localhost:5678"
    echo "4. Import workflows from ./workflows/"
    echo ""
}

main "$@"
