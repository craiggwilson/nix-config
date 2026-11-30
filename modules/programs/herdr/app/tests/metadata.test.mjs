import assert from "node:assert/strict";
import test from "node:test";

import { metadataDetails, metadataForAgent, parseMetadata } from "../workspace-console/metadata.js";

test("parses and displays optional agent metrics", () => {
  const snapshot = parseMetadata(JSON.stringify({
    version: 1,
    terminalId: "t1",
    session: {
      sessionId: "s1",
      title: "Refactor",
      model: { provider: "anthropic", id: "claude-sonnet", name: "Claude Sonnet" },
      context: { usedTokens: 12000, limitTokens: 200000 },
      cost: { amount: 0.12, currency: "USD" },
    },
  }));

  const session = metadataForAgent(snapshot, { address: "machine/t1", title: "OpenCode", tab_name: "Renamed tab" });
  const intl = globalThis.Intl;
  globalThis.Intl = undefined;
  let details;
  try {
    details = metadataDetails(session);
  } finally {
    globalThis.Intl = intl;
  }

  assert.equal(session.model.name, "Claude Sonnet");
  assert.deepEqual(details.parts.map(part => part.text), ["Claude Sonnet", "6% context", "$0.12"]);
  assert.deepEqual(details.parts.map(part => part.tone ?? null), [null, null, null]);
  assert.match(details.tooltip, /12K \/ 200K tokens/);
});

test("tints the context segment by pressure, matching the rounded percent shown", () => {
  const session = (usedTokens) => parseMetadata(JSON.stringify({
    version: 1,
    terminalId: "t1",
    session: { sessionId: "s1", context: { usedTokens, limitTokens: 1000 } },
  })).session;
  const toneAt = (usedTokens) => metadataDetails(session(usedTokens)).parts[0].tone ?? null;

  assert.equal(toneAt(500), null);
  assert.equal(toneAt(590), null);
  assert.equal(toneAt(600), "warn");
  assert.equal(toneAt(840), "warn");
  assert.equal(toneAt(849), "critical"); // rounds up to the shown 85%
  assert.equal(toneAt(850), "critical");
});

test("does not assign a snapshot to a different terminal", () => {
  const snapshot = parseMetadata(JSON.stringify({
    version: 1,
    terminalId: "t1",
    session: { sessionId: "s1", title: "One", model: { id: "m1" } },
  }));

  assert.equal(metadataForAgent(snapshot, { address: "t2", title: "One" }), null);
});

test("rejects unsupported contracts and ignores invalid metric fields", () => {
  assert.equal(parseMetadata('{"version":2,"terminalId":"t1","session":{}}'), null);

  const snapshot = parseMetadata(JSON.stringify({
    version: 1,
    terminalId: "t1",
    session: {
      sessionId: "s1",
      model: { id: "m1" },
      context: { usedTokens: -1, limitTokens: 100 },
      cost: { amount: 1, currency: "usd" },
    },
  }));

  const details = metadataDetails(snapshot.session);
  assert.deepEqual(details.parts.map(part => part.text), ["m1"]);
  assert.equal(details.tooltip, "Model: m1");
});
