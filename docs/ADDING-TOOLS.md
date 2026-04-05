# Adding Custom AI Tools

The AI Agent can use tools — sub-workflows that give it access to external data and actions (APIs, databases, calculations, etc.).

## How It Works

n8n's **Tool Workflow** node connects a sub-workflow to the AI Agent. When the agent decides it needs information, it calls the tool automatically.

## Step-by-Step

### 1. Create the Sub-Workflow

Copy the template:
```bash
cp workflows/_template-custom-tool.json workflows/my-tool.json
```

Edit `my-tool.json` and modify:
- **Name**: Give it a descriptive name
- **Parse Input**: Adjust parameter extraction
- **Business Logic**: Add your HTTP Request, Code, Database nodes
- **Format Response**: Return `{"response": "text the AI will see"}`

### 2. Import to n8n

Option A (script):
```bash
./scripts/import-workflows.sh
```

Option B (n8n UI):
1. Open n8n dashboard
2. Click "Add workflow" -> "Import from file"
3. Select your JSON file

### 3. Connect to AI Agent

In the **main-chatbot** workflow:

1. Open it in the n8n editor
2. Add a **Tool Workflow** node from the AI panel
3. Connect it to the **AI Agent** node's tools input
4. Configure:
   - **Name**: What the AI calls this tool (e.g., "check_inventory")
   - **Description**: When to use it (e.g., "Use this to check product stock levels. Input: product name or ID.")
   - **Workflow**: Select your imported sub-workflow

### 4. Update System Prompt

Edit `config/personality.md` and add tool usage instructions:

```markdown
# Available tools

- **check_inventory**: Check if a product is in stock. Use when the user asks about availability.
```

Restart n8n: `cd docker && docker compose restart n8n`

## Example: Weather Tool

```json
{
  "name": "Weather Lookup",
  "nodes": [
    {
      "type": "n8n-nodes-base.executeWorkflowTrigger",
      "name": "Trigger"
    },
    {
      "type": "n8n-nodes-base.httpRequest",
      "name": "Get Weather",
      "parameters": {
        "url": "https://api.weather.com/...",
        "sendBody": true,
        "bodyParameters": {
          "parameters": [{"name": "city", "value": "={{ $json.query }}"}]
        }
      }
    },
    {
      "type": "n8n-nodes-base.set",
      "name": "Format Response",
      "parameters": {
        "assignments": {
          "assignments": [{
            "name": "response",
            "value": "={{ $json.temperature }}C in {{ $json.city }}, {{ $json.conditions }}"
          }]
        }
      }
    }
  ]
}
```

## Tips

- **Description matters**: The AI uses the tool description to decide WHEN to call it. Be specific.
- **Return text**: The `response` field should be human-readable text, not raw JSON.
- **Error handling**: Use `onError: continueErrorOutput` on HTTP Request nodes.
- **Keep it fast**: Tools add latency. Optimize API calls.
