# n8n Memory Agents

<div align="center">

![n8n](https://img.shields.io/badge/n8n-LangChain-orange?style=for-the-badge&logo=n8n)
![Memory](https://img.shields.io/badge/Memory-Zep%20%7C%20PostgreSQL-blue?style=for-the-badge)
![AI](https://img.shields.io/badge/AI-Agent-GPT%204.1%20mini-green?style=for-the-badge)
![License](https://img.shields.io/badge/License-MIT-purple?style=for-the-badge)

**AI Chatbot with Persistent Memory using n8n LangChain**

[Features](#features) · [Architecture](#architecture) · [Setup](#setup) · [Workflows](#workflows) · [Documentation](#documentation)

</div>

---

## Overview

This project contains **AI chatbot workflows with persistent memory** built on n8n and LangChain. The bots can maintain conversation history and user context across sessions using multiple memory backends.

### Key Capabilities

- **Long-term Memory**: Remembers conversations across sessions using Zep
- **User Context**: Tracks user graphs and preferences
- **Chat History**: PostgreSQL-backed conversation storage
- **Context Window**: Efficient context management for LLM calls
- **Multi-Platform**: Telegram interface (easily extensible to Discord, Slack)

---

## Features

| Feature | Description |
|---------|-------------|
| 🤖 **AI Agents** | LangChain-powered agents with tool access |
| 🧠 **Zep Memory** | Long-term memory with semantic search |
| 💾 **PostgreSQL Memory** | Persistent chat history storage |
| 📊 **User Graphs** | User context and relationship tracking |
| 🔄 **Context Window** | Sliding window for recent context |
| 💬 **Telegram Bot** | User-friendly chat interface |
| 🔗 **OpenRouter** | Multi-model LLM support (GPT-4, Claude, etc.) |

---

## Architecture

### System Architecture

```
┌─────────────────────────────────────────────────────────────────────┐
│                      USER INTERFACE LAYER                             │
│  ┌─────────┐  ┌─────────┐  ┌─────────┐  ┌─────────┐              │
│  │Telegram │  │Discord  │  │ Slack   │  │  Web    │              │
│  └────┬────┘  └────┬────┘  └────┬────┘  └────┬────┘              │
└───────┼────────────┼───────────┼───────────┼─────────────────────────┘
        │            │           │           │
        └────────────┴───────────┴───────────┘
                        │
                        ▼
┌─────────────────────────────────────────────────────────────────────┐
│                      n8n WORKFLOW ENGINE                              │
│  ┌─────────────────────────────────────────────────────────────┐    │
│  │                    AI AGENT                                  │    │
│  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐        │    │
│  │  │  Memory    │  │   LLM       │  │   Tools     │        │    │
│  │  │  Retrieval │  │  (OpenRouter)│  │  (Optional) │        │    │
│  │  └─────────────┘  └─────────────┘  └─────────────┘        │    │
│  └─────────────────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────────────────┘
                        │
        ┌───────────────┼───────────────┐
        │               │               │
        ▼               ▼               ▼
┌───────────────┐ ┌───────────────┐ ┌───────────────┐
│  ZEP MEMORY   │ │   POSTGRESQL  │ │ USER GRAPH    │
│  (Long-term)  │ │ (Chat History)│ │ (Context)     │
└───────────────┘ └───────────────┘ └───────────────┘
```

### Workflow Flow

```
┌─────────────────────────────────────────────────────────────────────┐
│                     MESSAGE FLOW                                       │
└─────────────────────────────────────────────────────────────────────┘

     ┌─────────────┐
     │  Telegram   │
     │  Trigger    │
     └──────┬──────┘
            │
            ▼
     ┌─────────────┐     ┌─────────────┐
     │ User Graph  │────▶│   Code     │ (Extract user context)
     └──────┬──────┘     └──────┬──────┘
            │                   │
            │   ┌────────────────┘
            ▼   ▼
     ┌─────────────┐
     │Context Window│ (Recent messages)
     └──────┬──────┘
            │
            ▼
     ┌─────────────┐
     │   Merge     │ (Combine contexts)
     └──────┬──────┘
            │
            ▼
     ┌─────────────┐     ┌─────────────┐
     │  AI Agent   │────▶│    LLM     │ (OpenRouter)
     │  (LangChain)│     │  (GPT-4)   │
     └──────┬──────┘     └─────────────┘
            │
            ▼
     ┌─────────────┐
     │ Add Memory  │ (Store for future)
     └──────┬──────┘
            │
            ▼
     ┌─────────────┐
     │Send Response│ (Telegram)
     └─────────────┘
```

### Memory Systems

| Memory Type | Backend | Purpose | Retention |
|-------------|---------|---------|-----------|
| **Zep** | Zep Cloud/Self-hosted | Semantic memory, cross-session | Permanent |
| **PostgreSQL** | Your database | Chat history, structured data | Permanent |
| **Buffer Window** | In-memory | Recent context, sliding window | Session |
| **User Graph** | Custom API | User relationships, preferences | Permanent |

---

## Setup

### Prerequisites

- n8n instance (v1.0+)
- PostgreSQL database
- Telegram Bot Token
- OpenRouter API key
- (Optional) Zep account

### 1. Install n8n

```bash
# Using Docker
docker run -d \
  --name n8n \
  -p 5678:5678 \
  -v n8n_data:/home/node/.n8n \
  n8nio/n8n:latest
```

### 2. Install Required n8n Nodes

Install these community nodes in your n8n instance:

```
@n8n/n8n-nodes-langchain
```

### 3. Configure Environment

Create a `.env` file:

```env
# Telegram
TELEGRAM_BOT_TOKEN=your_telegram_bot_token

# OpenRouter (LLM)
OPENROUTER_API_KEY=sk-or-v1-...

# Database
POSTGRES_HOST=localhost
POSTGRES_PORT=5432
POSTGRES_DB=n8n_memory
POSTGRES_USER=n8n
POSTGRES_PASSWORD=your_password

# Zep (Optional)
ZEP_API_KEY=your_zep_api_key
ZEP_API_URL=https://api.getzep.com
```

### 4. Import Workflows

1. Open n8n → Settings → Import from File
2. Import the workflow JSON files from `workflows/`

### 5. Configure Credentials

In n8n, create these credentials:

| Credential | Type | Fields |
|------------|------|--------|
| Telegram | Telegram API | Bot Token |
| OpenRouter | Generic API | API Key |
| PostgreSQL | PostgreSQL | Host, Database, User, Password |
| Zep | Generic API | API Key, API URL |

---

## Workflows

### 1. Simple Memory Agent (`simple-memory-agent.json`)

**Use case**: Basic chatbot with Zep memory

```
Telegram Trigger → AI Agent (Zep) → Send Message
```

**Features**:
- Minimal setup
- Zep for long-term memory
- Fast response

### 2. Full Memory Agent (`full-memory-agent.json`)

**Use case**: Advanced chatbot with all memory systems

```
Telegram Trigger → Context Window + User Graph → Merge → AI Agent → Add Memory → Send Message
```

**Features**:
- User graph for context
- PostgreSQL chat history
- Zep semantic memory
- Buffer window for recent context

### 3. Postgres Memory Agent (`postgres-memory-agent.json`)

**Use case**: Self-hosted solution without external services

```
Telegram Trigger → User Graph → Code → AI Agent (PostgreSQL) → Add Memory → Send Message
```

**Features**:
- PostgreSQL-only memory
- No external dependencies
- Full data control

---

## Documentation

### Memory Systems Explained

#### Zep Memory
Zep provides persistent, searchable memory for AI applications:

```javascript
// How it works
1. User sends message
2. Message is embedded (vectorized)
3. Stored in Zep with user session ID
4. Relevant memories retrieved via similarity search
5. Included in LLM context
```

#### PostgreSQL Chat Memory
Store full conversation history:

```sql
-- Schema (created automatically by workflow)
CREATE TABLE chat_history (
  id SERIAL PRIMARY KEY,
  user_id VARCHAR(255),
  role VARCHAR(50),
  content TEXT,
  created_at TIMESTAMP DEFAULT NOW()
);
```

#### User Graph
Track user information and relationships:

```javascript
// Example user graph structure
{
  "user_id": "12345",
  "name": "John",
  "preferences": {
    "language": "en",
    "timezone": "UTC"
  },
  "sessions": ["session1", "session2"],
  "last_seen": "2024-01-15T10:30:00Z"
}
```

---

## Configuration

### Changing the LLM Model

Edit the OpenRouter node and change the model:

| Model | Cost | Speed | Quality |
|-------|------|-------|---------|
| `gpt-4o-mini` | Low | Fast | Good |
| `gpt-4o` | High | Medium | Best |
| `claude-3-haiku` | Low | Fast | Good |
| `claude-3-sonnet` | Medium | Medium | Excellent |

### Adjusting Memory Window

In the Context Window node, modify:

```javascript
{
  "windowSize": 10,  // Number of messages
  "memoryKey": "chat_history"
}
```

### Adding Custom Tools

In the AI Agent node, add tools:

```javascript
{
  "tools": [
    {"type": "function", "name": "search", "description": "..."},
    {"type": "function", "name": "calculate", "description": "..."}
  ]
}
```

---

## Troubleshooting

| Issue | Solution |
|-------|----------|
| Bot not responding | Check Telegram bot token |
| LLM errors | Verify OpenRouter API key |
| Memory not working | Check Zep/PostgreSQL credentials |
| Context not loading | Check Context Window configuration |

### Enable Debug Mode

```bash
# In n8n
export DEBUG=*
n8n
```

### Check Logs

```bash
docker logs n8n
```

---

## Extending

### Add Discord Support

1. Add Discord trigger node
2. Update message format
3. Configure Discord bot token

### Add Slack Support

1. Add Slack trigger node
2. Configure Slack app credentials
3. Set up slash commands

### Add Web Interface

1. Add Webhook trigger
2. Create HTML/CSS frontend
3. Connect to workflow

---

## License

MIT License - see [LICENSE](LICENSE) for details.

---

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Submit a pull request

---

<div align="center">

**Built with ❤️ using n8n and LangChain**

</div>
