<h1 align="center">WhatsApp Chatbot Factory</h1>
<p align="center"><b>A clone-and-configure template for a GPT-backed WhatsApp chatbot on n8n and Evolution API.</b><br><sub>Personal tool: reusable deployment template</sub></p>
<p align="center">
  <img alt="n8n" src="https://img.shields.io/badge/n8n-EA4B71?style=flat-square&logo=n8n&logoColor=white">
  <img alt="Docker Compose" src="https://img.shields.io/badge/Docker_Compose-2496ED?style=flat-square&logo=docker&logoColor=white">
  <img alt="PostgreSQL" src="https://img.shields.io/badge/PostgreSQL_16-4169E1?style=flat-square&logo=postgresql&logoColor=white">
  <img alt="Redis" src="https://img.shields.io/badge/Redis_7-DC382D?style=flat-square&logo=redis&logoColor=white">
  <img alt="OpenAI" src="https://img.shields.io/badge/OpenAI-412991?style=flat-square&logo=openai&logoColor=white">
</p>

<table>
<tr><td width="25%"><b>What</b></td><td>Two shell scripts take an empty server to a working WhatsApp bot: config, stack, credentials, workflows, webhook.</td></tr>
<tr><td><b>Why it's interesting</b></td><td>Redis message batching, validated multi-part replies with retries, human-paced delivery, multimodal input behind flags, and one-command bootstrap.</td></tr>
<tr><td><b>Stack</b></td><td>n8n 1.76, Evolution API, OpenAI (gpt-4o, whisper-1), Postgres 16, Redis 7, Docker Compose, optional Supabase + pgvector</td></tr>
<tr><td><b>Proof</b></td><td>Post-deploy smoke test (<code>scripts/validate.sh</code>); workflows tested by hand</td></tr>
</table>

## Highlights

- **Message batching with Redis** — messages are queued per sender; after a wait only the newest execution continues and answers them all as one prompt (`workflows/main-chatbot.json`).
- **Validated, multi-part replies** — answers are split into up to three parts; a code node rejects empty or truncated output and retries at most twice.
- **Human-paced delivery** — a "typing…" presence per part, timed from word count at a configurable WPM with jitter, clamped to 0.8–25 s.
- **Multimodal input behind flags** — voice notes via Whisper, images via a vision model, both join the text path; `/reset` clears chat memory.
- **One-command bootstrap** — builds the n8n image, waits for health, creates credentials via REST, imports workflows, registers the webhook (`scripts/deploy.sh`).

## Getting started

Requires Docker with Compose v2, `jq`, `openssl`, an OpenAI API key, an Evolution API instance, and a public HTTPS URL for the n8n webhook (Caddy, Cloudflare Tunnel or ngrok).

```bash
git clone https://github.com/cimode/whatsapp-chatbot-factory my-chatbot && cd my-chatbot
./scripts/setup.sh     # interactive: writes .env, generates secrets
./scripts/deploy.sh    # builds, starts, bootstraps n8n + Evolution, validates
```

Then scan the QR code for your Evolution instance and send the number a message.

<details><summary><b>Configuration</b></summary>

- The bot's personality lives in `config/personality.md`, which is mounted into the container and loaded at startup.
- `.env.example` lists the variables and marks each one required, optional or auto-generated.
- Batching wait: `CHATBOT_BATCH_WAIT_SECONDS`. Pacing: `CHATBOT_TYPING_*`, `CHATBOT_READ_RECEIPT_DELAY_MS` (read receipts and a randomized pre-processing delay are configurable).
- `scripts/setup.sh` generates the n8n encryption key and the Postgres password with `openssl rand` and quotes every value it writes to `.env`, so a multi-line personality prompt can't break the file or be executed when the file is sourced.

Longer walkthroughs: `docs/USER-GUIDE.md`, `docs/QUICKSTART.md`, `docs/ARCHITECTURE.md`, `docs/TROUBLESHOOTING.md`, `docs/COST-ESTIMATION.md`.

</details>

<details><summary><b>Architecture</b></summary>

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

- **Batching in detail.** Each incoming message is pushed to a Redis list keyed by sender, and the workflow then waits `CHATBOT_BATCH_WAIT_SECONDS`. Only the execution holding the newest message continues: it reads the whole list, joins the messages into one prompt, and clears the key. All other executions stop. See the `Redis Push/Pull`, `Is Latest Sender?` and `Aggregate Messages` nodes. An example of rejected output is `[end of conversation data]`.
- **Bootstrap order.** `scripts/deploy.sh` builds a custom n8n image that bundles the Evolution API community node, waits for Postgres, Redis and n8n to report healthy, creates the n8n credentials through the REST API, imports the sub-workflows before the main workflow, configures the Evolution instance and webhook, and finishes with `scripts/validate.sh`.
- **Tools.** The agent has n8n's Think tool attached, and `workflows/_template-custom-tool.json` is a starting point for adding your own tools (see `docs/ADDING-TOOLS.md`). Audio, image, file and response-splitter steps are also shipped as standalone sub-workflows.

| Area | Choice |
|---|---|
| Orchestration | n8n 1.76 (custom image, `docker/n8n/Dockerfile`) with `n8n-nodes-evolution-api` |
| WhatsApp gateway | Evolution API (bring your own, or co-locate with `docker/docker-compose.evolution.yml`) |
| LLM | OpenAI (`gpt-4o` by default, `whisper-1` for audio) |
| State | Postgres 16 (n8n data and chat memory), Redis 7 (batching) |
| Optional | Supabase migrations for conversation and message tables with a counter trigger, a pgvector `documents` table with a `match_documents` function for RAG, and daily analytics tables |

</details>

<details><summary><b>Project structure</b></summary>

```
config/       personality prompt, feature and pacing settings
docker/       compose files and the custom n8n image
scripts/      setup, deploy, credential/workflow import, validation
supabase/     optional SQL migrations (logging, pgvector, analytics)
workflows/    n8n workflow exports (main bot + sub-workflows + tool template)
docs/         guides
```

</details>

<details><summary><b>Trade-offs and next steps</b></summary>

- The Supabase schema is included, but the main workflow doesn't write to it yet. Conversation logging and analytics still need to be wired into the workflow.
- Some settings in `.env.example` (`CHATBOT_HOURLY_MESSAGE_LIMIT`, file processing in the main flow) are placeholders the main workflow doesn't read yet.
- Evolution API uses WhatsApp Web, not the official Cloud API. That suits prototypes and small deployments. Anything at scale should move to the Cloud API.
- The workflows are tested only by hand. The validation script checks health and that the workflows were imported, not how the bot behaves.

</details>

---
<sub>Built by <a href="https://cimodev.vercel.app">Cristian Moreno</a> · <a href="https://www.linkedin.com/in/cristianfmorenoc">LinkedIn</a> · <a href="https://github.com/cimode">More repos</a></sub>
