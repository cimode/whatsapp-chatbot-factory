# Anti-Meta-Detection Features

WhatsApp (Meta) can detect and ban accounts that behave like automated bots. This factory includes several countermeasures.

**Important**: These reduce risk but don't eliminate it. Evolution API uses Baileys (unofficial WhatsApp Web protocol), which is inherently detectable.

## Features

### 1. Dynamic Typing Simulation

Instead of fixed delays, typing time is calculated from message length:

```
base_delay = (word_count / WPM) * 60 * 1000
jitter = random(-jitter%, +jitter%) * base_delay
final_delay = clamp(base_delay + jitter, 800ms, 25000ms)
```

Default: 180 WPM with 25% jitter. Short messages get quick responses, long ones take longer.

### 2. Composing Presence

Before each message part, the bot sends a "typing..." indicator via Evolution API's `sendPresence` endpoint. The user sees the typing bubble.

### 3. Read Receipts

Messages are marked as "read" (blue checkmarks) before processing begins, with a configurable delay (default: 1.5s). Instant read receipts are a bot signal.

### 4. Pre-Processing Delay

After the message batching window closes, a random 0-5 second delay is added before processing begins. This simulates a human who doesn't instantly see every message.

### 5. Presence Management

The bot sets itself as "available" only when processing a message, then "paused" after responding. This avoids the "always online" bot pattern.

### 6. Rate Limiting

Redis tracks outbound messages per hour. If the bot is responding too fast, artificial delays are introduced.

### 7. Message Batching

When a user sends multiple messages quickly, they're batched and processed as one. This prevents rapid-fire individual responses (a clear bot behavior).

## Configuration

In `.env`:
```env
CHATBOT_TYPING_WPM=180
CHATBOT_TYPING_JITTER_PERCENT=25
CHATBOT_READ_RECEIPT_DELAY_MS=1500
CHATBOT_COMPOSING_ENABLED=true
CHATBOT_PRE_PROCESSING_DELAY_MAX_MS=5000
CHATBOT_HOURLY_MESSAGE_LIMIT=60
CHATBOT_PRESENCE_MANAGEMENT=true
```

## Number Warmup Guide

New WhatsApp numbers should be gradually ramped up:

| Period | Max Conversations/Day |
|--------|----------------------|
| Day 1 | 5 |
| Day 2-3 | 15 |
| Day 4-7 | 30 |
| Week 2+ | Gradually increase |

## Additional Recommendations

- **Never initiate conversations** — only respond to incoming messages
- **Vary response patterns** — the system prompt should produce diverse responses
- **Monitor quality rating** — check WhatsApp Business dashboard regularly
- **Have a backup number** — keep a second SIM ready
- **Don't send bulk messages** — even with delays, bulk outreach is detectable
- **Use a real profile picture and business description** — empty profiles get flagged
