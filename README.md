# WhatsApp Chatbot Factory

Clone this repo to spin up a fully configured WhatsApp AI chatbot in minutes.

**Stack:** n8n + Evolution API + OpenAI + Redis + Postgres + Supabase

## Quick Start

```bash
# 1. Clone
git clone <this-repo> my-chatbot && cd my-chatbot

# 2. Configure (interactive)
./scripts/setup.sh

# 3. Deploy
./scripts/deploy.sh

# 4. Scan QR code -> Send a WhatsApp message -> Get a response!
```

## What You Get

- WhatsApp chatbot powered by GPT-4o via Evolution API
- Text, voice, image, and file support (configurable)
- Message batching (handles rapid-fire messages intelligently)
- Dynamic typing simulation (anti-detection)
- Read receipts and composing presence
- Conversation memory (Postgres)
- Conversation logging (Supabase)
- Extensible AI tools system

## Architecture

```
WhatsApp -> Evolution API -> Webhook -> n8n Workflow
                                           |
                        +------------------+------------------+
                        |                  |                  |
                     Text/Audio/      Redis Batching     AI Agent (GPT-4o)
                     Image Processing                        |
                                                    +--------+--------+
                                                    |        |        |
                                                  Memory   Think   Custom Tools
                                                (Postgres)
                                                    |
                                           Response Splitter
                                                    |
                                        Typing Simulation + Send
                                                    |
                                           Evolution API -> WhatsApp
```

## Configuration

All configuration is via `.env` variables. Key settings:

| Variable | Description | Default |
|----------|-------------|---------|
| `CHATBOT_PERSONALITY_PROMPT` | AI system prompt | Comedian bot |
| `CHATBOT_ENABLE_VOICE` | Voice message transcription | `true` |
| `CHATBOT_ENABLE_IMAGES` | Image analysis | `true` |
| `CHATBOT_ENABLE_FILES` | File processing | `false` |
| `CHATBOT_TYPING_WPM` | Simulated typing speed | `180` |
| `CHATBOT_BATCH_WAIT_SECONDS` | Message batching window | `10` |

Edit `config/personality.md` to customize the bot's personality.

## Adding Custom Tools

See [docs/ADDING-TOOLS.md](docs/ADDING-TOOLS.md) for the guide.

## Documentation

- **[USER-GUIDE.md](docs/USER-GUIDE.md) - Complete walkthrough (start here)**
- [QUICKSTART.md](docs/QUICKSTART.md) - 5-minute setup steps
- [ARCHITECTURE.md](docs/ARCHITECTURE.md) - System architecture
- [ADDING-TOOLS.md](docs/ADDING-TOOLS.md) - How to add AI tools
- [ANTI-DETECTION.md](docs/ANTI-DETECTION.md) - Anti-Meta-detection features
- [TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) - Common issues
- [COST-ESTIMATION.md](docs/COST-ESTIMATION.md) - Running costs

## Requirements

- Docker + Docker Compose v2
- OpenAI API key
- Evolution API instance
- Public HTTPS URL for webhooks (Caddy, Cloudflare Tunnel, or ngrok)
- Supabase project (optional, for conversation logging)

## License

MIT
