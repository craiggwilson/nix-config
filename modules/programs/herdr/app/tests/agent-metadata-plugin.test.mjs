import assert from "node:assert/strict";
import { mkdtemp, readFile, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";

test("binds the selected TUI session to its terminal and refreshes usage", async () => {
  const previousHome = process.env.HOME;
  const previousTerminalId = process.env.HC_TERMINAL_ID;
  const previousSetInterval = globalThis.setInterval;
  const previousClearInterval = globalThis.clearInterval;
  const root = await mkdtemp(join(tmpdir(), "herdr-agent-metadata-"));
  process.env.HOME = root;
  process.env.HC_TERMINAL_ID = "t-test";
  let tick;
  globalThis.setInterval = callback => { tick = callback; return 1; };
  globalThis.clearInterval = () => {};
  let route = { type: "session", sessionID: "s1" };
  const sessions = {
    s1: { id: "s1", title: "First", model: { providerID: "provider", id: "model" }, cost: 0.25 },
    s2: { id: "s2", title: "Second", model: { providerID: "provider", id: "model" }, cost: 0.5 },
  };
  const messages = {
    s1: [
      { id: "old", type: "assistant", tokens: { input: 100, output: 1, reasoning: 0, cache: { read: 0, write: 0 } } },
      { id: "compact", type: "compaction", status: "completed" },
      { id: "current", type: "assistant", model: { providerID: "provider", id: "model" }, tokens: {
        input: 10000, output: 100, reasoning: 200, cache: { read: 300, write: 400 },
      } },
    ],
    s2: [{ id: "current-2", type: "assistant", model: { providerID: "provider", id: "model" }, tokens: {
      input: 2000, output: 20, reasoning: 10, cache: { read: 30, write: 40 },
    } }],
  };
  const listeners = new Map();
  let cleanup;

  try {
    const { setupMetadata } = await import("../agent-metadata-plugin.js");
    cleanup = await setupMetadata({
      ui: { router: { current: () => route } },
      data: {
        location: {
          default: () => ({ directory: "/repo" }),
          model: {
            sync: async () => {},
            list: () => [{ providerID: "provider", id: "model", name: "Example", limit: { context: 200000 } }],
          },
        },
        on: (type, callback) => {
          listeners.set(type, callback);
          return () => listeners.delete(type);
        },
        session: {
          cost: sessionID => sessions[sessionID]?.cost,
          get: sessionID => sessions[sessionID],
          message: {
            list: sessionID => messages[sessionID],
            sync: async () => {},
          },
          sync: async () => {},
        },
      },
    });

    const file = join(root, ".local/state/herdr/agent-metadata/t-test.json");
    const snapshot = JSON.parse(await readFile(file, "utf8"));
    assert.equal(snapshot.version, 1);
    assert.equal(snapshot.session.sessionId, "s1");
    assert.equal(snapshot.session.model.name, "Example");
    assert.deepEqual(snapshot.session.context, { usedTokens: 11000, limitTokens: 200000 });
    assert.deepEqual(snapshot.session.cost, { amount: 0.25, currency: "USD" });

    route = { type: "session", sessionID: "s2" };
    await tick();
    assert.equal(JSON.parse(await readFile(file, "utf8")).session.sessionId, "s2");

    sessions.s2.cost = 1.25;
    messages.s2 = [{ id: "current-2", type: "assistant", model: { providerID: "provider", id: "model" }, tokens: {
      input: 4000, output: 20, reasoning: 10, cache: { read: 30, write: 40 },
    } }];
    await listeners.get("session.usage.updated")({ data: { sessionID: "s2" } });
    const updated = JSON.parse(await readFile(file, "utf8"));
    assert.equal(updated.session.sessionId, "s2");
    assert.deepEqual(updated.session.context, { usedTokens: 4100, limitTokens: 200000 });
    assert.deepEqual(updated.session.cost, { amount: 1.25, currency: "USD" });

    route = { type: "home" };
    await tick();
    await assert.rejects(readFile(file, "utf8"), { code: "ENOENT" });
  } finally {
    await cleanup?.();
    process.env.HOME = previousHome;
    process.env.HC_TERMINAL_ID = previousTerminalId;
    globalThis.setInterval = previousSetInterval;
    globalThis.clearInterval = previousClearInterval;
    await rm(root, { recursive: true, force: true });
  }
});
