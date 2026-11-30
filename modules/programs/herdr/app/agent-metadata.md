# Agent metadata contract

Runtime adapters may publish `~/.local/state/herdr/agent-metadata/<terminal-id>.json` for their Herdr terminal. The file is a snapshot, replaced atomically by the adapter; it contains metrics only, never prompts or transcripts.

```json
{
  "version": 1,
  "terminalId": "t1",
  "updatedAt": "2026-11-30T12:00:00.000Z",
  "session": {
    "sessionId": "runtime-session-id",
    "title": "Task title",
    "model": { "provider": "provider-id", "id": "model-id", "name": "Display name" },
    "context": { "usedTokens": 12000, "limitTokens": 200000 },
    "cost": { "amount": 0.12, "currency": "USD" }
  }
}
```

`version`, `terminalId`, and `session.sessionId` are required; the snapshot represents the session currently selected in that terminal. Title, model, context, and cost are optional. `context.usedTokens` is the runtime's current context usage, not cumulative tokens; `limitTokens` is optional. `cost` is the runtime's reported session total and is omitted when unavailable; it may be an estimate and need not include child sessions. The terminal ID is the join key; the panel does not infer a session from titles. A runtime with no active session removes its snapshot. New fields require a contract version change only when their meaning or existing field shapes change.
