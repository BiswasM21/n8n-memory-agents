# Workflow Component Guide

This document explains each component of the memory agent workflows.

## Node Types

### Triggers

#### Telegram Trigger
Listens for incoming Telegram messages.

```javascript
{
  "type": "n8n-nodes-base.telegramTrigger",
  "parameters": {
    "updates": ["message"],
    "additionalFields": {}
  }
}
```

**Configuration**:
- `updates`: What events to listen for (`message`, `edited_message`, etc.)
- Credentials: Telegram Bot Token

---

### AI & Memory Nodes

#### AI Agent (LangChain)
The core agent that processes messages using LLM and memory.

```javascript
{
  "type": "@n8n/n8n-nodes-langchain.agent",
  "parameters": {
    "promptType": "define",
    "text": "={{ $json.message.text }}",
    "options": {}
  }
}
```

**Memory Connections**:
- `ai_memory`: Connected to memory backends (Zep, PostgreSQL, Buffer)
- `ai_languageModel`: Connected to LLM (OpenRouter)

#### Zep Memory
Long-term semantic memory using Zep.

```javascript
{
  "type": "@n8n/n8n-nodes-langchain.memoryZep",
  "parameters": {
    "sessionId": "={{ $json.message.chat.id }}",
    "options": {
      "topK": 5,
      "similarityThreshold": 0.5
    }
  }
}
```

**Configuration**:
- `sessionId`: Unique identifier for the user/conversation
- `topK`: Number of memories to retrieve
- `similarityThreshold`: Minimum similarity score (0-1)

#### PostgreSQL Chat Memory
Persistent chat history storage.

```javascript
{
  "type": "@n8n/n8n-nodes-langchain.memoryPostgresChat",
  "parameters": {
    "tableName": "chat_history",
    "sessionIdColumn": "user_id"
  }
}
```

**Database Schema**:
```sql
CREATE TABLE chat_history (
  id SERIAL PRIMARY KEY,
  user_id VARCHAR(255) NOT NULL,
  role VARCHAR(50) NOT NULL,
  content TEXT NOT NULL,
  created_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_chat_user ON chat_history(user_id);
CREATE INDEX idx_chat_created ON chat_history(created_at);
```

#### Buffer Window Memory
Sliding window for recent messages.

```javascript
{
  "type": "@n8n/n8n-nodes-langchain.memoryBufferWindow",
  "parameters": {
    "windowSize": 10,
    "memoryKey": "chat_history"
  }
}
```

**Configuration**:
- `windowSize`: Number of recent messages to keep
- `memoryKey`: Key to store memory under

---

### LLM Nodes

#### OpenRouter (GPT-4, Claude, etc.)
Multi-model LLM via OpenRouter.

```javascript
{
  "type": "@n8n/n8n-nodes-langchain.lmChatOpenRouter",
  "parameters": {
    "model": "openai/gpt-4o-mini",
    "options": {
      "temperature": 0.7,
      "maxTokens": 1000
    }
  }
}
```

**Available Models**:
| Model | Provider | Cost | Best For |
|-------|----------|------|----------|
| `openai/gpt-4o-mini` | OpenAI | $0.15/1M | Fast responses |
| `openai/gpt-4o` | OpenAI | $2.50/1M | High quality |
| `anthropic/claude-3-haiku` | Anthropic | $0.25/1M | Fast, cheap |
| `anthropic/claude-3-sonnet` | Anthropic | $3.00/1M | Complex tasks |

---

### Utility Nodes

#### Code Node
JavaScript execution for data transformation.

**Example: Extract user context**
```javascript
// Get user ID from Telegram message
const chatId = $input.first().json.message.chat.id;
const message = $input.first().json.message.text;

return [{
  json: {
    user_id: chatId,
    message: message,
    timestamp: new Date().toISOString()
  }
}];
```

#### Merge Node
Combines multiple data streams.

```javascript
// Configuration: Pass through for each input
// Input 1: Context window data
// Input 2: User graph data
```

#### HTTP Request
External API calls for user graph, context, etc.

```javascript
{
  "type": "n8n-nodes-base.httpRequest",
  "parameters": {
    "url": "https://api.example.com/user/{{ $json.user_id }}",
    "method": "GET"
  }
}
```

---

## Workflow Variations

### 1. Simple Memory Agent (Zep Only)

```
┌──────────────────┐
│ Telegram Trigger │
└────────┬─────────┘
         │
         ▼
┌──────────────────┐
│ Zep Memory       │ ◀── Session context
└────────┬─────────┘
         │
         ▼
┌──────────────────┐     ┌──────────────────┐
│ OpenRouter LLM   │────▶│ AI Agent         │
└──────────────────┘     └────────┬─────────┘
                                  │
                                  ▼
                         ┌──────────────────┐
                         │ Telegram Send    │
                         └──────────────────┘
```

**Best for**: Simple chatbots, prototypes

### 2. Full Memory Agent

```
┌──────────────────┐
│ Telegram Trigger │
└────────┬─────────┘
         │
    ┌────┴────┐
    ▼         ▼
┌────────┐ ┌────────┐
│Context │ │ User   │     ┌────────┐
│Window  │ │ Graph  │────▶│ Code   │
└───┬────┘ └───┬────┘     └───┬────┘
    │          │              │
    └──────────┴──────────────┘
                     │
                     ▼
              ┌──────────────┐
              │ Merge        │
              └──────┬───────┘
                     │
                     ▼
              ┌──────────────┐
              │ AI Agent     │ ◀─── Multiple memories
              └──────┬───────┘
                     │
                     ▼
              ┌──────────────┐
              │ Add Memory   │
              └──────┬───────┘
                     │
                     ▼
              ┌──────────────┐
              │ Telegram Send │
              └──────────────┘
```

**Best for**: Production chatbots, complex requirements

### 3. PostgreSQL Memory Agent

```
┌──────────────────┐
│ Telegram Trigger │
└────────┬─────────┘
         │
         ▼
┌──────────────────┐
│ User Graph       │
└────────┬─────────┘
         │
         ▼
┌──────────────────┐
│ Code (Process)   │
└────────┬─────────┘
         │
         ▼
┌──────────────────┐
│ PostgreSQL       │ ◀─── Chat history
│ Memory           │
└────────┬─────────┘
         │
         ▼
┌──────────────────┐     ┌──────────────────┐
│ OpenRouter LLM  │────▶│ AI Agent         │
└──────────────────┘     └────────┬─────────┘
                                  │
                                  ▼
                         ┌──────────────────┐
                         │ Add Memory      │
                         └────────┬─────────┘
                                  │
                                  ▼
                         ┌──────────────────┐
                         │ Telegram Send    │
                         └──────────────────┘
```

**Best for**: Self-hosted, no external services

---

## Configuration Guide

### Setting Up Telegram Bot

1. Open Telegram and search for @BotFather
2. Send `/newbot`
3. Follow prompts to create bot
4. Copy the bot token

### Setting Up OpenRouter

1. Go to https://openrouter.ai/
2. Sign up and get API key
3. Add credits (starts with free credits)
4. Copy API key

### Setting Up Zep (Optional)

1. Go to https://www.getzep.com/
2. Sign up for account
3. Create project
4. Get API key and URL

### Setting Up PostgreSQL

```bash
# Create database
createdb n8n_memory

# Create user
createuser -P n8n_user

# Grant privileges
psql -c "GRANT ALL PRIVILEGES ON DATABASE n8n_memory TO n8n_user;"
```

---

## Error Handling

### Common Issues

| Error | Cause | Solution |
|-------|-------|----------|
| `Telegram: 401 Unauthorized` | Invalid bot token | Recheck bot token |
| `OpenRouter: 401 Unauthorized` | Invalid API key | Regenerate API key |
| `PostgreSQL: connection refused` | Database not running | Start PostgreSQL |
| `Zep: 404 Not Found` | Invalid session | Check session ID format |

### Debug Tips

1. **Test each node individually** - Execute from specific nodes to isolate issues
2. **Check credentials** - Ensure all credentials are properly configured
3. **View input/output** - Inspect data at each node to find issues
4. **Enable error workflow** - Set up error workflow for notifications

---

## Performance Tips

1. **Limit memory retrieval** - Set reasonable `topK` values
2. **Use efficient models** - Use `gpt-4o-mini` for speed
3. **Batch operations** - Group operations where possible
4. **Cache frequently used data** - Use Code nodes to cache results
