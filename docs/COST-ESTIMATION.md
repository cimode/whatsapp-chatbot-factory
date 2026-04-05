# Cost Estimation

## Per-Project Monthly Costs

| Component | Free Tier | Low Volume | High Volume |
|-----------|-----------|------------|-------------|
| **VPS** (Docker host) | - | $5-10/mo | $20-40/mo |
| **OpenAI API** | - | $5-15/mo | $50-200/mo |
| **Supabase** | Free (500MB) | Free | $25/mo (Pro) |
| **WhatsApp Number** | $0 (personal SIM) | $0 | $5-15/mo (business) |
| **Domain + SSL** | $0 (Cloudflare) | $10/yr | $10/yr |
| **Total** | - | **~$15-25/mo** | **~$100-280/mo** |

## OpenAI Cost Breakdown

Per conversation (average 10 messages):

| Model | Cost/1K tokens | Avg tokens/conv | Cost/conv |
|-------|---------------|-----------------|-----------|
| GPT-4o | $2.50/$10 in/out | ~3K in, 1K out | ~$0.02 |
| GPT-4o-mini | $0.15/$0.60 | ~3K in, 1K out | ~$0.001 |
| Whisper | $0.006/min | 30s avg audio | ~$0.003 |
| Vision | Same as GPT-4o | ~1K tokens | ~$0.01 |

**Example**: 100 conversations/day with GPT-4o:
- Text only: 100 * $0.02 * 30 days = **~$60/mo**
- With voice (30%): + 30 * $0.003 * 30 = **+$2.70/mo**
- With images (10%): + 10 * $0.01 * 30 = **+$3/mo**

**Tip**: The response splitter uses GPT-4o-mini (~10x cheaper than GPT-4o) to keep costs down.

## VPS Recommendations

| Provider | Plan | RAM | Cost |
|----------|------|-----|------|
| Hetzner | CX22 | 4GB | $4.50/mo |
| DigitalOcean | Basic | 2GB | $6/mo |
| Vultr | Cloud | 2GB | $6/mo |
| AWS Lightsail | Medium | 4GB | $20/mo |

Minimum: 2GB RAM, 2 vCPU for n8n + Redis + Postgres.

## Scaling Tips

- Use GPT-4o-mini for the response splitter (already configured)
- Increase `CHATBOT_BATCH_WAIT_SECONDS` to reduce duplicate processing
- Set `EXECUTIONS_DATA_MAX_AGE=72` to prune old n8n execution data
- Monitor Redis memory usage (`redis-cli info memory`)
