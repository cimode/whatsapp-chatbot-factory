# Troubleshooting

## Common Issues

### n8n won't start
```bash
cd docker && docker compose logs n8n
```
Common causes:
- Port 5678 already in use: change `N8N_PORT` in `.env`
- Invalid encryption key: regenerate with `openssl rand -hex 32`
- Postgres not ready: increase `depends_on` timeout

### Webhook not receiving messages

1. Check webhook URL is publicly accessible:
   ```bash
   curl -X POST https://your-url/webhook/whatsapp -d '{"test":true}'
   ```
2. Verify Evolution API webhook config:
   ```bash
   curl -s $EVOLUTION_API_URL/webhook/find/$INSTANCE -H "apikey: $KEY"
   ```
3. Check n8n workflow is active (not paused)

### Bot responds to every message fragment

The Redis batching window may be too short. Increase `CHATBOT_BATCH_WAIT_SECONDS` from 10 to 15 or 20.

### "Invalid or empty response" retries

The AI Agent is returning garbage. Check:
- OpenAI API key is valid and has credits
- System prompt in `config/personality.md` is properly formatted
- Memory table isn't corrupted: clear with `/reset` command

### Audio/Image processing fails

1. Check voice/images are enabled in `.env`
2. Verify OpenAI API key has access to Whisper/Vision models
3. Check Evolution API is sending media URLs (not just metadata)
4. Evolution API needs `webhookBase64: true` for media

### Redis connection errors

```bash
docker compose exec redis redis-cli ping
```
Should return `PONG`. If not, check Docker network connectivity.

### WhatsApp disconnects

The instance may need reconnection:
```bash
./scripts/configure-evolution.sh
```
Scan the new QR code.

### Memory/context issues

Users can clear their conversation history by sending `/reset`.

To clear all memory:
```bash
docker compose exec postgres psql -U n8n -d n8n -c "DELETE FROM chat_memory;"
```

## Logs

```bash
# All services
cd docker && docker compose logs -f

# Specific service
cd docker && docker compose logs -f n8n
cd docker && docker compose logs -f redis
cd docker && docker compose logs -f postgres
```

## Reset Everything

```bash
cd docker
docker compose down -v    # WARNING: deletes all data
docker compose up -d
./scripts/deploy.sh       # Re-bootstrap
```
