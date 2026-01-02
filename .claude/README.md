# Claude Code MCP Configuration

This directory contains MCP (Model Context Protocol) server configurations that are automatically loaded by Claude Code when working in this project.

## Configured Servers

- **context7** - Shared knowledge graph for multi-agent context
- **supabase** - Database and storage for agent coordination

## Adding More MCPs

Edit `mcp_servers.json` to add more servers:

```json
{
  "mcpServers": {
    "context7": { "command": "npx", "args": ["@upstash/context7-mcp"] },
    "supabase": { "command": "npx", "args": ["-y", "@supabase/mcp-server"] },
    "your-server": { "command": "command", "args": ["--arg1", "--arg2"] }
  }
}
```

## Environment Variables

Some MCPs require API keys. Set them in your shell or `.env`:

```bash
export UPSTASH_REDIS_REST_URL="your-url"
export UPSTASH_REDIS_REST_TOKEN="your-token"
export SUPABASE_URL="your-url"
export SUPABASE_ANON_KEY="your-key"
```
