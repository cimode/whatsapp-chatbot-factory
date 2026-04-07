# User Guide - WhatsApp Chatbot Factory

This guide walks you through everything: how the system works, how to configure each piece, and how to create chatbot projects for your clients.

---

## Table of Contents

1. [How It Works (Big Picture)](#1-how-it-works)
2. [What You Need Before Starting](#2-what-you-need)
3. [Creating a New Chatbot Project](#3-creating-a-new-project)
4. [Configuration Reference (Every Option Explained)](#4-configuration-reference)
5. [Customizing the Bot Personality](#5-customizing-the-personality)
6. [Feature Modules (Voice, Images, Files)](#6-feature-modules)
7. [Anti-Detection Settings](#7-anti-detection-settings)
8. [Conversation Storage (Supabase)](#8-conversation-storage)
9. [Adding AI Tools for Client Business Logic](#9-adding-ai-tools)
10. [Managing Multiple Client Projects](#10-managing-multiple-projects)
11. [Day-to-Day Operations](#11-day-to-day-operations)
12. [Understanding the n8n Workflow](#12-understanding-the-workflow)

---

## 1. How It Works

```
   Your client's customer
         |
         | sends WhatsApp message
         v
   Evolution API (WhatsApp bridge)
         |
         | forwards via webhook
         v
   n8n (your chatbot brain)
         |
    +----+----+----+
    |    |    |    |
   Text Audio Image File    <-- Routes by message type
    |    |    |    |
    +----+----+----+
         |
    Redis Batching           <-- Groups rapid messages together
         |
    AI Agent (GPT-4o)        <-- Processes with personality + memory + tools
         |
    Response Splitter        <-- Breaks long answers into natural WhatsApp messages
         |
    Typing Simulation        <-- Makes it look human (typing..., read receipts)
         |
    Evolution API
         |
         v
   Customer sees response
```

**Each chatbot project is a fully isolated Docker stack:**
- Its own n8n instance (workflow engine)
- Its own Redis (message batching)
- Its own Postgres (chat memory)
- Connected to its own WhatsApp number via Evolution API
- Optionally saves conversations to Supabase

Nothing is shared between projects. You can run 10 different chatbots on the same server, each in their own Docker stack with different ports.

---

## 2. What You Need

### Required for every project

| What | Where to get it | Cost |
|------|----------------|------|
| **Server** with Docker | Any VPS: Hetzner ($5/mo), DigitalOcean ($6/mo), etc. | $5-20/mo |
| **OpenAI API key** | [platform.openai.com/api-keys](https://platform.openai.com/api-keys) | Pay per use |
| **Evolution API** | Self-hosted or use existing instance | Free (self-hosted) |
| **WhatsApp number** | Any phone number with WhatsApp | SIM card cost |
| **Public URL** | For n8n webhooks (Caddy, Cloudflare Tunnel, or ngrok) | Free - $10/yr |

### Optional

| What | When needed | Cost |
|------|-------------|------|
| **Supabase project** | If you want to save/analyze conversations | Free tier available |
| **Domain name** | For production deployments | ~$10/yr |

### On your machine (to run the setup)

- Docker + Docker Compose v2
- `curl` (usually pre-installed)
- `jq` (install: `brew install jq` or `apt install jq`)

---

## 3. Creating a New Chatbot Project

### Step 1: Clone the factory

```bash
git clone <factory-repo-url> client-chatbot
cd client-chatbot
```

### Step 2: Run interactive setup

```bash
./scripts/setup.sh
```

The script will ask you for:

```
[?] Project name: andare-bot
[?] Timezone: America/Bogota
[?] OpenAI API Key: sk-...
[?] OpenAI Model (default: gpt-4o): gpt-4o
[?] Evolution API URL: https://evo.myserver.com
[?] Evolution API Global Key: my-secret-key
[?] WhatsApp Instance Name: andare-bot
[?] n8n Public Webhook URL: https://andare-n8n.myserver.com
[?] n8n Port (default: 5678): 5680
[?] Supabase URL: https://xxx.supabase.co
[?] Supabase Service Key: eyJ...
[?] Enable voice messages? y
[?] Enable image analysis? y
[?] Enable file processing? n
```

This creates your `.env` file with all configuration + auto-generated secrets.

### Step 3: Customize the personality

Edit `config/personality.md` — this is the AI's system prompt. Replace the default comedian with your client's brand voice.

### Step 4: Deploy

```bash
./scripts/deploy.sh
```

This does everything automatically:
1. Builds Docker images (n8n with Evolution API node)
2. Starts n8n + Redis + Postgres
3. Waits for all services to be healthy
4. Creates n8n credentials (OpenAI, Redis, Postgres, Evolution API, Supabase)
5. Imports all workflow JSON files into n8n
6. Activates the workflows
7. Creates the WhatsApp instance in Evolution API
8. Sets the webhook pointing to your n8n
9. Shows the QR code to connect WhatsApp
10. Runs a smoke test

### Step 5: Connect WhatsApp

Scan the QR code with the client's phone. Done!

### Step 6: Test

Send a WhatsApp message to the connected number. You should get a response within a few seconds.

---

## 4. Configuration Reference

All configuration lives in the `.env` file. Here's every option explained:

### Project Identity

| Variable | What it does | Example |
|----------|-------------|---------|
| `PROJECT_NAME` | Unique name, used for Docker naming | `andare-bot` |
| `COMPOSE_PROJECT_NAME` | Docker Compose prefix (same as project name) | `andare-bot` |
| `TIMEZONE` | Server timezone for timestamps | `America/Bogota` |

### n8n Settings

| Variable | What it does | Example |
|----------|-------------|---------|
| `N8N_ENCRYPTION_KEY` | Encrypts stored credentials. **Auto-generated.** Losing this = losing all credentials | `a1b2c3...` |
| `N8N_HOST` | Hostname for n8n UI | `localhost` |
| `N8N_PORT` | Port for n8n. **Change this for multiple projects on one server** | `5678` |
| `N8N_PROTOCOL` | `http` or `https` | `https` |
| `N8N_WEBHOOK_URL` | Public URL where Evolution API sends webhooks. Must be HTTPS in production | `https://n8n.myserver.com` |

**Important for multiple projects:** Each project needs a different `N8N_PORT` (5678, 5679, 5680, etc.) and a different `N8N_WEBHOOK_URL`.

### OpenAI

| Variable | What it does | Example |
|----------|-------------|---------|
| `OPENAI_API_KEY` | Your OpenAI API key | `sk-proj-...` |
| `OPENAI_MODEL` | Model for the AI Agent | `gpt-4o` (best), `gpt-4o-mini` (cheaper) |

**Cost tip:** The response splitter always uses `gpt-4o-mini` regardless of this setting, to keep costs down.

### Evolution API

| Variable | What it does | Example |
|----------|-------------|---------|
| `EVOLUTION_API_URL` | Base URL of your Evolution API instance | `https://evo.myserver.com` |
| `EVOLUTION_API_KEY` | Global API key for Evolution API | `my-secret-key` |
| `EVOLUTION_INSTANCE_NAME` | Name for this WhatsApp instance. **Must be unique per project** | `andare-bot` |
| `EVOLUTION_PORT` | Only if co-locating Evolution API in Docker | `8080` |

### Database (Internal)

| Variable | What it does | Default |
|----------|-------------|---------|
| `POSTGRES_DB` | Database name | `n8n` |
| `POSTGRES_USER` | Database user | `n8n` |
| `POSTGRES_PASSWORD` | Database password. **Auto-generated** | (random) |

You normally don't touch these. They're internal to the Docker stack.

### Supabase (External)

| Variable | What it does | Example |
|----------|-------------|---------|
| `SUPABASE_URL` | Your Supabase project URL | `https://xxx.supabase.co` |
| `SUPABASE_SERVICE_KEY` | Service role key (full access) | `eyJ...` |

Leave empty to disable conversation logging.

### Chatbot Behavior

| Variable | What it does | Default | Range |
|----------|-------------|---------|-------|
| `CHATBOT_PERSONALITY_PROMPT` | The AI's personality/instructions | Comedian | any text |
| `CHATBOT_BATCH_WAIT_SECONDS` | How long to wait for more messages before processing | `10` | 5-30 |
| `CHATBOT_MAX_RESPONSE_PARTS` | Max message chunks per response | `3` | 1-5 |
| `CHATBOT_ENABLE_VOICE` | Process voice messages (Whisper transcription) | `true` | true/false |
| `CHATBOT_ENABLE_IMAGES` | Analyze images (GPT Vision) | `true` | true/false |
| `CHATBOT_ENABLE_FILES` | Process documents (text extraction) | `false` | true/false |
| `CHATBOT_ENABLE_CONVERSATION_SAVING` | Log conversations to Supabase | `true` | true/false |

### Anti-Detection Settings

| Variable | What it does | Default | Recommendation |
|----------|-------------|---------|----------------|
| `CHATBOT_TYPING_WPM` | Simulated typing speed (words per minute) | `180` | 150-220 |
| `CHATBOT_TYPING_JITTER_PERCENT` | Random variation in typing speed | `25` | 15-35 |
| `CHATBOT_READ_RECEIPT_DELAY_MS` | Delay before marking message as "read" | `1500` | 1000-3000 |
| `CHATBOT_COMPOSING_ENABLED` | Show "typing..." bubble before responding | `true` | Keep true |
| `CHATBOT_PRE_PROCESSING_DELAY_MAX_MS` | Random delay before processing starts | `5000` | 2000-8000 |
| `CHATBOT_HOURLY_MESSAGE_LIMIT` | Max outbound messages per hour (rate limit) | `60` | 30-100 |
| `CHATBOT_PRESENCE_MANAGEMENT` | Toggle online/offline status automatically | `true` | Keep true |

---

## 5. Customizing the Personality

The file `config/personality.md` is the AI's brain. This is the **system prompt** — the instructions that tell the AI who it is and how to behave.

### For a sales bot (like OCTTO):

```markdown
# Role
You are a sales advisor for [BRAND NAME], specialized in [products].
Your goal is to convert conversations into purchases with a professional,
warm, and persuasive tone.

# Response rules
- Keep messages under 120 characters when possible
- Use emojis sparingly (1-2 per message)
- Never repeat questions the customer already answered
- Always advance to the next commercial action:
  1. Understand the need
  2. Recommend options
  3. Confirm price/stock
  4. Take the order
  5. Close the payment

# Current date
Today is: {{ $now }}

# Customer info
Name: {{ $('Standardize Input').item.json.senderName }}
```

### For a customer support bot:

```markdown
# Role
You are a friendly customer support agent for [COMPANY].
Help customers resolve issues quickly and efficiently.

# Rules
- Be empathetic and patient
- If you can't solve the issue, say so honestly
- Offer to escalate to a human agent when needed
- Keep responses concise for WhatsApp

# Current date
Today is: {{ $now }}
```

### For a restaurant order bot:

```markdown
# Role
You are the order-taking assistant for [RESTAURANT NAME].
Help customers place orders from our menu.

# Menu
[Paste your menu here or reference a tool that looks it up]

# Rules
- Confirm each item and quantity
- Ask about customizations
- Summarize the order before confirming
- Provide estimated delivery time
```

**After editing:** Restart n8n to pick up the new prompt:
```bash
cd docker && docker compose restart n8n
```

### Dynamic variables in the prompt

You can use these n8n expressions inside `personality.md`:

| Expression | Value |
|------------|-------|
| `{{ $now }}` | Current date/time |
| `{{ $('Standardize Input').item.json.senderName }}` | Customer's WhatsApp name |
| `{{ $('Standardize Input').item.json.senderId }}` | Customer's phone (JID format) |

---

## 6. Feature Modules

### Text (always on)

Handles `conversation` and `extendedTextMessage` types from WhatsApp. No configuration needed.

### Voice (`CHATBOT_ENABLE_VOICE=true`)

When a customer sends a voice note:
1. Audio is downloaded from Evolution API
2. Converted to a compatible format
3. Transcribed using OpenAI Whisper
4. The transcription is sent to the AI Agent as text

**Cost:** ~$0.003 per 30-second voice message (Whisper pricing).

**When to disable:** If the client doesn't need voice support, or to reduce costs.

### Images (`CHATBOT_ENABLE_IMAGES=true`)

When a customer sends a photo:
1. Image is downloaded
2. Analyzed using GPT-4o Vision
3. A text description is sent to the AI Agent

**Use cases:** Customer sends a photo of a product they want, a screenshot of an error, a photo of a damaged item.

**Cost:** ~$0.01 per image (Vision pricing).

### Files (`CHATBOT_ENABLE_FILES=false`)

When a customer sends a document (PDF, etc.):
1. File is downloaded
2. Text is extracted (first 2000 characters)
3. The content is sent to the AI Agent

**Off by default** because most chatbot use cases don't need it.

### When a disabled feature receives a message

If someone sends a voice note but `CHATBOT_ENABLE_VOICE=false`, the message is marked as "unsupported" and the AI receives an empty input. You can customize this behavior in the main workflow.

---

## 7. Anti-Detection Settings

These features make the bot behave more like a human on WhatsApp, reducing the risk of Meta detecting and banning the account.

### How typing simulation works

Instead of responding instantly (obvious bot), the system:

1. **Marks message as read** — with a 1.5s delay (not instant)
2. **Waits randomly** — 0-5 seconds before starting to process (simulates human picking up phone)
3. **Shows "typing..."** — sends composing presence via Evolution API
4. **Waits proportionally** — longer messages = longer typing time:
   - "ok" (1 word) → ~800ms delay
   - "Here are 3 options for your size" (8 words) → ~2.7s delay
   - Long paragraph (50 words) → ~16s delay
5. **Adds randomness** — ±25% jitter so timing isn't perfectly predictable

### Tuning guide

| Scenario | Recommended settings |
|----------|---------------------|
| **Casual chat bot** | WPM=180, jitter=25%, pre-delay=5000ms |
| **Fast customer support** | WPM=250, jitter=15%, pre-delay=2000ms |
| **Very cautious (new number)** | WPM=140, jitter=35%, pre-delay=8000ms, limit=30/hr |

### Message batching explained

When a customer sends:
```
"hi"                    (sent at 10:00:00)
"I need help"           (sent at 10:00:02)
"with my last order"    (sent at 10:00:04)
```

Without batching, the bot would try to respond to each message separately (3 responses!).

With batching (`CHATBOT_BATCH_WAIT_SECONDS=10`):
1. "hi" arrives → pushed to Redis → wait 10s
2. "I need help" arrives → pushed to Redis → wait 10s
3. "with my last order" arrives → pushed to Redis → wait 10s
4. After 10s, the last execution pulls ALL messages: "hi\nI need help\nwith my last order"
5. AI processes them as one combined message → single coherent response

**Increase to 15-20** if customers frequently send many short messages.
**Decrease to 5-8** if fast response time is more important.

---

## 8. Conversation Storage (Supabase)

When enabled (`CHATBOT_ENABLE_CONVERSATION_SAVING=true`), every conversation is logged to Supabase with:

- **conversations** table: One row per unique customer session (phone + instance)
- **messages** table: Every inbound/outbound message with timestamps, type, content, token usage, processing time
- **analytics_daily** table: Daily summary for monitoring

### Setting up Supabase

1. Create a free project at [supabase.com](https://supabase.com/dashboard)
2. Go to **SQL Editor** and run each migration file in order:
   - `supabase/migrations/001_conversations.sql`
   - `supabase/migrations/002_vector_store.sql` (optional, for RAG)
   - `supabase/migrations/003_analytics.sql`
3. Go to **Settings > API** and copy:
   - Project URL → `SUPABASE_URL`
   - `service_role` key → `SUPABASE_SERVICE_KEY`

### Querying conversations

```sql
-- Recent conversations
SELECT * FROM conversations ORDER BY last_message_at DESC LIMIT 20;

-- All messages from a phone number
SELECT * FROM messages WHERE session_id = '573001234567' ORDER BY created_at;

-- Daily stats
SELECT * FROM analytics_summary WHERE instance_name = 'andare-bot';
```

---

## 9. Adding AI Tools for Client Business Logic

Tools give the AI access to your client's specific systems (inventory, CRM, ordering, etc.).

### Quick example: Inventory check tool

1. Create `workflows/check-inventory.json`:
   - Trigger → HTTP Request to client's API → Format stock response
2. Import it to n8n
3. In the main workflow, add a "Tool Workflow" node connected to the AI Agent
4. Set name: `check_inventory`, description: `Check product stock by name or ID`
5. Add to personality prompt: "Use check_inventory when customers ask about availability"

See [ADDING-TOOLS.md](ADDING-TOOLS.md) for the full step-by-step guide.

### Common tools you'll build for clients

| Tool | What it does |
|------|-------------|
| Check inventory | Query product stock |
| Send product images | Send photos via Evolution API |
| Search products | Filter by category, price, size |
| Place order | Create order in client's system |
| Check order status | Look up existing orders |
| Schedule appointment | Book time slots |
| FAQ lookup | Search knowledge base |

---

## 10. Managing Multiple Client Projects

### On the same server

Each project is a separate Docker Compose stack. The key is **different ports**:

| Project | N8N_PORT | EVOLUTION_INSTANCE | N8N_WEBHOOK_URL |
|---------|----------|-------------------|-----------------|
| Client A | 5678 | client-a-bot | https://a.n8n.myserver.com |
| Client B | 5679 | client-b-bot | https://b.n8n.myserver.com |
| Client C | 5680 | client-c-bot | https://c.n8n.myserver.com |

Each project folder is independent:
```
~/projects/
  client-a-chatbot/     # Port 5678
  client-b-chatbot/     # Port 5679
  client-c-chatbot/     # Port 5680
```

### Reverse proxy (Caddy example)

```
a.n8n.myserver.com {
    reverse_proxy localhost:5678
}
b.n8n.myserver.com {
    reverse_proxy localhost:5679
}
c.n8n.myserver.com {
    reverse_proxy localhost:5680
}
```

### Shared Evolution API

All projects can share one Evolution API instance. Each project creates its own **instance** (different `EVOLUTION_INSTANCE_NAME`), which connects to a different WhatsApp number.

### Resource estimation per project

| Resource | Per Project |
|----------|-----------|
| RAM | ~500MB-1GB |
| Disk | ~200MB + logs |
| CPU | Minimal (spikes during AI processing) |

A $20/month VPS (4GB RAM) can comfortably run 3-4 chatbot projects.

---

## 11. Day-to-Day Operations

### Checking status

```bash
cd docker && docker compose ps        # Service status
cd docker && docker compose logs -f    # Live logs
```

### Restarting after config changes

```bash
cd docker && docker compose restart n8n
```

### WhatsApp disconnected?

```bash
./scripts/configure-evolution.sh       # Re-scan QR code
```

### Customer wants to clear chat history

They send `/reset` in the chat. The bot clears their memory and confirms.

### Manually clearing all memory

```bash
cd docker && docker compose exec postgres psql -U n8n -d n8n -c "DELETE FROM chat_memory;"
```

### Updating the factory (new version)

```bash
git stash                              # Save your customizations
git pull                               # Get updates
git stash pop                          # Reapply customizations
cd docker && docker compose build      # Rebuild
cd docker && docker compose up -d      # Restart
```

### Stopping a project

```bash
cd docker && docker compose down       # Stop (keeps data)
cd docker && docker compose down -v    # Stop + DELETE ALL DATA
```

### Viewing n8n workflow editor

Open `http://localhost:<N8N_PORT>` in your browser. From here you can:
- See workflow executions (debug issues)
- Edit the system prompt directly
- Add/remove AI tools
- Test individual nodes

---

## 12. Understanding the n8n Workflow

When you open the main workflow in n8n, here's what each section does:

### Left section: Input Processing
```
Webhook → Mark as Read → Switch (text/audio/image)
  → Extract Text
  → Voice Enabled? → Download → Convert → Transcribe → Audio Result
  → Images Enabled? → Download → Convert → Analyze → Image Result
  → Unsupported Type
All merge into → Standardize Input
```

### Center: Routing + Batching
```
Standardize Input → Is /reset?
  → No: Prepare Batching → Redis Push → Wait → Redis Pull → Is Latest? → Aggregate → Cleanup
  → Yes: Clear Memory → Send Confirmation
```

### Right-center: AI Brain
```
Aggregate → Pre-Processing Delay → AI Agent
  ↑ OpenAI Chat Model (GPT-4o)
  ↑ Postgres Chat Memory (last 25 messages)
  ↑ Think Tool (reasoning)
  ↑ [Your custom tools connect here]
```

### Right: Response + Sending
```
AI Agent → Split Response (GPT-4o-mini)
  → Validate → Response Valid?
    → No: Increment Retry → back to AI Agent (max 2 retries)
    → Yes: Calculate Typing Delays
      → Composing Part 1 → Wait → Send Part 1 → Has Part 2?
        → Yes: Composing Part 2 → Wait → Send Part 2 → Has Part 3?
          → Yes: Composing Part 3 → Wait → Send Part 3
        → No: Set Presence Offline
```

---

## Document Map

| Doc | What it covers |
|-----|----------------|
| **This file (USER-GUIDE.md)** | Everything, end to end |
| [QUICKSTART.md](QUICKSTART.md) | 5-minute setup steps |
| [ARCHITECTURE.md](ARCHITECTURE.md) | Technical system design |
| [ADDING-TOOLS.md](ADDING-TOOLS.md) | Step-by-step tool creation |
| [ANTI-DETECTION.md](ANTI-DETECTION.md) | Anti-ban feature details |
| [TROUBLESHOOTING.md](TROUBLESHOOTING.md) | Common problems + fixes |
| [COST-ESTIMATION.md](COST-ESTIMATION.md) | Monthly cost calculator |
