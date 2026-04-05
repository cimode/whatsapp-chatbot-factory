# Quick Start Guide

## Prerequisites

1. **Docker** + Docker Compose v2 ([install](https://docs.docker.com/get-docker/))
2. **OpenAI API key** ([get one](https://platform.openai.com/api-keys))
3. **Evolution API** instance running and accessible
4. **Public HTTPS URL** for n8n webhooks (see below)
5. **Supabase** project (optional, [create free](https://supabase.com/dashboard))

### Setting Up a Public URL

Your n8n instance needs a public HTTPS URL for Evolution API webhooks.

**Production (recommended):**
- Use a reverse proxy (Caddy, Nginx, Traefik) with auto-TLS
- Point a subdomain to your server: `n8n.yourdomain.com`

**Development:**
- Cloudflare Tunnel (free): `cloudflared tunnel --url http://localhost:5678`
- ngrok: `ngrok http 5678`

## Step 1: Clone

```bash
git clone <repo-url> my-chatbot
cd my-chatbot
```

## Step 2: Setup

```bash
./scripts/setup.sh
```

This interactive script will:
- Check prerequisites (Docker, curl, jq)
- Ask for your API keys and URLs
- Generate encryption keys and passwords
- Create your `.env` file

## Step 3: Deploy

```bash
./scripts/deploy.sh
```

This will:
1. Build and start Docker services (n8n, Redis, Postgres)
2. Wait for health checks
3. Create n8n credentials
4. Import all workflows
5. Configure Evolution API webhook
6. Show QR code for WhatsApp connection

## Step 4: Connect WhatsApp

Scan the QR code shown in the terminal with your WhatsApp app.

## Step 5: Test

Send a message to the connected WhatsApp number. You should receive a funny response from your comedian bot!

## Customization

### Change personality
Edit `config/personality.md`, then restart n8n:
```bash
cd docker && docker compose restart n8n
```

### Toggle features
Edit `.env` and set:
```
CHATBOT_ENABLE_VOICE=false
CHATBOT_ENABLE_IMAGES=false
```
Then restart: `cd docker && docker compose restart n8n`

### Add AI tools
See [ADDING-TOOLS.md](ADDING-TOOLS.md)

## Stopping

```bash
cd docker && docker compose down
```

## Updating

```bash
git pull
cd docker && docker compose build && docker compose up -d
```
