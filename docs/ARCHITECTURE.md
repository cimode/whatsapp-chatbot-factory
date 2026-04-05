# Architecture

## Overview

The chatbot factory is a self-contained Docker stack that processes WhatsApp messages through an AI pipeline.

## Components

### Docker Services

| Service | Purpose | Port |
|---------|---------|------|
| **n8n** | Workflow engine + AI orchestration | 5678 |
| **Redis** | Message batching + rate limiting | internal |
| **Postgres** | n8n database + chat memory | internal |

**External services** (not in Docker):
- **Evolution API** - WhatsApp integration (Baileys-based)
- **Supabase** - Conversation logging + optional RAG vector store
- **OpenAI** - GPT (chat), Whisper (audio), Vision (images)

### Message Flow

```
1. User sends WhatsApp message
2. Evolution API receives it and calls n8n webhook
3. n8n marks message as read (anti-detection)
4. Switch routes by message type:
   - Text: extract directly
   - Audio: download -> transcribe (Whisper) -> text
   - Image: download -> analyze (Vision) -> description text
5. Redis batching: push to list, wait N seconds, pull all
   - If this execution has the latest message -> process
   - If not -> discard (another execution will handle it)
6. AI Agent processes aggregated messages with:
   - System prompt (personality)
   - Chat memory (last 25 messages)
   - Think tool (reasoning)
   - Any custom tools you've added
7. Response is split into 1-3 natural conversational parts
8. For each part:
   - Calculate typing delay (WPM-based + jitter)
   - Send "composing" presence
   - Wait (simulated typing)
   - Send message
9. Set presence to "paused" (offline simulation)
```

### Workflow Files

| File | Purpose | Nodes |
|------|---------|-------|
| `main-chatbot.json` | Core flow | ~48 |
| `audio-pipeline.json` | Voice transcription | 5 |
| `image-pipeline.json` | Image analysis | 5 |
| `file-pipeline.json` | File text extraction | 4 |
| `response-splitter.json` | Response chunking | 2 |
| `_template-custom-tool.json` | Tool skeleton | 4 |

### Configuration System

All runtime config uses n8n's `$env` mechanism:
- Workflows reference `{{ $env["VARIABLE_NAME"] }}`
- Variables are passed from `.env` -> docker-compose -> n8n container
- Changes take effect on container restart (no re-import needed)

### Redis Batching Pattern

When a user sends multiple messages quickly (e.g., "hi", "I need help", "with my order"), the batching system:

1. Each message execution pushes to a Redis list (key = phone number)
2. Each execution waits N seconds (configurable)
3. After waiting, pulls ALL messages from the list
4. Checks if THIS execution's message was the LAST one added
5. If yes: processes all messages as one aggregated input
6. If no: discards (the last execution will handle everything)

This prevents the bot from responding to each fragment separately.

### Anti-Detection

See [ANTI-DETECTION.md](ANTI-DETECTION.md) for details.

### Database Schema

**Postgres (local):**
- `chat_memory` - n8n's Postgres Chat Memory table (auto-created)

**Supabase (external):**
- `conversations` - Conversation sessions
- `messages` - Individual messages with metadata
- `analytics_daily` - Daily aggregation
- `documents` - RAG vector store (optional)
