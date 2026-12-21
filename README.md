# WhatsApp Chatbot Factory

A clone-and-configure template for running a GPT-backed WhatsApp chatbot on n8n and Evolution API. Two shell scripts take you from an empty server to a working bot: one writes the config, the other starts the stack, creates the credentials, imports the workflows and registers the webhook.

![n8n](https://img.shields.io/badge/n8n-EA4B71?style=flat-square&logo=n8n&logoColor=white)
![Docker](https://img.shields.io/badge/Docker_Compose-2496ED?style=flat-square&logo=docker&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL_16-4169E1?style=flat-square&logo=postgresql&logoColor=white)
![Redis](https://img.shields.io/badge/Redis_7-DC382D?style=flat-square&logo=redis&logoColor=white)
![Supabase](https://img.shields.io/badge/Supabase-3FCF8E?style=flat-square&logo=supabase&logoColor=white)
![OpenAI](https://img.shields.io/badge/OpenAI-412991?style=flat-square&logo=openai&logoColor=white)

## Highlights

- **Message batching with Redis.** People often send three short messages in a row. Each incoming message is pushed to a Redis list keyed by sender, and the workflow then waits `CHATBOT_BATCH_WAIT_SECONDS`. Only the execution holding the newest message continues: it reads the whole list, joins the messages into one prompt, and clears the key. All other executions stop. The result is one coherent reply rather than three overlapping ones (see the `Redis Push/Pull`, `Is Latest Sender?` and `Aggregate Messages` nodes in `workflows/main-chatbot.json`).
- **Validated, multi-part replies.** An OpenAI step splits the agent's answer into up to three message parts. A code node rejects empty or truncated output (for example, `[end of conversation data]`) and retries at most twice before sending.
- **Human-paced delivery.** Each part is preceded by a "typing…" presence for a time computed from its word count at a configurable WPM, with jitter, clamped to 0.8–25 s. Read receipts and a randomized pre-processing delay are also configurable (`CHATBOT_TYPING_*`, `CHATBOT_READ_RECEIPT_DELAY_MS`).
- **Multimodal input behind feature flags.** Voice notes are transcribed with Whisper and images are described with a vision model, after which both join the text path. Each is controlled by an `.env` flag. A `/reset` command clears the sender's Postgres chat memory.
- **One-command bootstrap.** `scripts/deploy.sh` builds a custom n8n image that bundles the Evolution API community node, waits for Postgres, Redis and n8n to report healthy, creates the n8n credentials through the REST API, imports the sub-workflows before the main workflow, configures the Evolution instance and webhook, and finishes with a smoke test (`scripts/validate.sh`).
- **Secrets generated on setup.** `scripts/setup.sh` generates the n8n encryption key and the Postgres password with `openssl rand` and quotes every value it writes to `.env`, so a multi-line personality prompt can't break the file or be executed when the file is sourced.

## Architecture

```mermaid
flowchart LR
  WA[WhatsApp] --> EVO[Evolution API]
  EVO -->|webhook| N8N[n8n: main-chatbot]
  N8N -->|voice / image| OAI1[Whisper / Vision]
  N8N --> R[(Redis: batching)]
  N8N --> AG[AI Agent: GPT-4o]
  AG --> PG[(Postgres: chat memory)]
  AG --> SPLIT[Split + validate]
  SPLIT -->|typing delay per part| EVO
```

The agent has n8n's Think tool attached, and `workflows/_template-custom-tool.json` is a starting point for adding your own tools (see `docs/ADDING-TOOLS.md`). Audio, image, file and response-splitter steps are also shipped as standalone sub-workflows.

## Tech stack

- **Orchestration:** n8n 1.76 (custom image, `docker/n8n/Dockerfile`) with `n8n-nodes-evolution-api`
- **WhatsApp gateway:** Evolution API (bring your own, or co-locate with `docker/docker-compose.evolution.yml`)
- **LLM:** OpenAI (`gpt-4o` by default, `whisper-1` for audio)
- **State:** Postgres 16 (n8n data and chat memory), Redis 7 (batching)
- **Optional:** Supabase migrations for conversation and message tables with a counter trigger, a pgvector `documents` table with a `match_documents` function for RAG, and daily analytics tables

## Getting started

Requirements: Docker with Compose v2, `jq`, `openssl`, an OpenAI API key, an Evolution API instance, and a public HTTPS URL for the n8n webhook (Caddy, Cloudflare Tunnel or ngrok).

```bash
git clone https://github.com/cimode/whatsapp-chatbot-factory my-chatbot && cd my-chatbot
./scripts/setup.sh     # interactive: writes .env, generates secrets
./scripts/deploy.sh    # builds, starts, bootstraps n8n + Evolution, validates
```

Then scan the QR code for your Evolution instance and send the number a message. The bot's personality lives in `config/personality.md`, which is mounted into the container and loaded at startup. `.env.example` lists the variables and marks each one required, optional or auto-generated.

Longer walkthroughs: `docs/USER-GUIDE.md`, `docs/QUICKSTART.md`, `docs/ARCHITECTURE.md`, `docs/TROUBLESHOOTING.md`, `docs/COST-ESTIMATION.md`.

## Project structure

```
config/       personality prompt, feature and pacing settings
docker/       compose files and the custom n8n image
scripts/      setup, deploy, credential/workflow import, validation
supabase/     optional SQL migrations (logging, pgvector, analytics)
workflows/    n8n workflow exports (main bot + sub-workflows + tool template)
docs/         guides
```

## Limitations and next steps

- The Supabase schema is included, but the main workflow doesn't write to it yet. Conversation logging and analytics still need to be wired into the workflow.
- Some settings in `.env.example` (`CHATBOT_HOURLY_MESSAGE_LIMIT`, file processing in the main flow) are placeholders the main workflow doesn't read yet.
- Evolution API uses WhatsApp Web, not the official Cloud API. That suits prototypes and small deployments. Anything at scale should move to the Cloud API.
- The workflows are tested only by hand. The validation script checks health and that the workflows were imported, not how the bot behaves.

---

Built by [Cristian Moreno](https://cimodev.vercel.app) · [LinkedIn](https://www.linkedin.com/in/cristianfmorenoc)
