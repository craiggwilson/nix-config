// OpenCode's in-process adapter for Herdr's shared agent metadata contract.
import { randomUUID } from "node:crypto";
import { mkdir, rename, rm, writeFile } from "node:fs/promises";
import { homedir } from "node:os";
import { join } from "node:path";

const EVENT_TYPES = ["session.deleted", "session.step.ended", "session.updated", "session.usage.updated"];
const HEARTBEAT_MS = 15_000;
const ROUTE_POLL_MS = 1_000;

function activeSessionId(route) {
  return route?.type === "session" && typeof route.sessionID === "string" ? route.sessionID : null;
}

function lastAssistantWithUsage(messages, boundary) {
  // Match OpenCode's context ring: compaction resets usage, and reverts exclude later messages.
  const boundaryIndex = boundary ? messages.findIndex(message => message.id === boundary) : -1;
  if (boundary && boundaryIndex < 0) return null;
  const end = boundaryIndex < 0 ? messages.length : boundaryIndex;
  const compactionIndex = messages.findLastIndex((message, index) =>
    message.type === "compaction" && message.status === "completed" && index < end);
  return messages.findLast((message, index) =>
    message.type === "assistant" && message.tokens && index > compactionIndex && index < end) ?? null;
}

function contextTokens(tokens) {
  return tokens.input + tokens.output + tokens.reasoning + tokens.cache.read + tokens.cache.write;
}

export async function setupMetadata(context) {
  // Only the TUI client has both its Herdr terminal ID and the session route it currently displays.
  const terminalId = process.env.HC_TERMINAL_ID?.split("/").at(-1);
  if (typeof terminalId !== "string" || !/^[A-Za-z0-9._-]+$/.test(terminalId)) return;

  const directory = join(homedir(), ".local", "state", "herdr", "agent-metadata");
  const file = join(directory, `${terminalId}.json`);
  const location = context.location ?? context.data.location.default();
  let models = [];
  if (location) {
    try {
      await context.data.location.model.sync(location);
      models = context.data.location.model.list(location) ?? [];
    } catch (error) {
      console.warn("herdr metadata: model list unavailable", error);
    }
  }

  let activeId = null;
  let generation = 0;
  let lastRefresh = 0;
  let refreshRequested = false;
  let refreshWork = null;
  let writing = Promise.resolve();
  let closed = false;

  const clearSnapshot = () => {
    writing = writing.catch(() => {}).then(() => rm(file, { force: true }));
    return writing;
  };

  const writeSnapshot = (snapshot, sessionId, version) => {
    writing = writing.catch(() => {}).then(async () => {
      if (closed || version !== generation || sessionId !== activeId) return;
      await mkdir(directory, { recursive: true, mode: 0o700 });
      const temporary = `${file}.${process.pid}.${randomUUID()}.tmp`;
      await writeFile(temporary, JSON.stringify(snapshot), { mode: 0o600 });
      if (closed || version !== generation || sessionId !== activeId) {
        await rm(temporary, { force: true });
        return;
      }
      await rename(temporary, file);
    });
    return writing;
  };

  const publish = async (sessionId, version) => {
    await context.data.session.sync(sessionId);
    await context.data.session.message.sync(sessionId);
    const session = context.data.session.get(sessionId);
    if (!session) throw new Error(`active session unavailable: ${sessionId}`);
    const messages = context.data.session.message.list(sessionId) ?? [];
    const last = lastAssistantWithUsage(messages, session.revert?.messageID);
    const modelRef = last?.model ?? session.model;
    const model = modelRef && models.find(item => item.providerID === modelRef.providerID && item.id === modelRef.id);
    const usedTokens = last?.tokens ? contextTokens(last.tokens) : null;
    const cost = context.data.session.cost(sessionId) ?? session.cost;
    const snapshot = {
      version: 1,
      terminalId,
      updatedAt: new Date().toISOString(),
      session: {
        sessionId: session.id,
        title: session.title ?? null,
        ...(modelRef ? { model: {
          provider: modelRef.providerID,
          id: modelRef.id,
          name: model?.name ?? null,
        } } : {}),
        ...(usedTokens === null ? {} : { context: {
          usedTokens,
          ...(model?.limit?.context ? { limitTokens: model.limit.context } : {}),
        } }),
        ...(Number.isFinite(cost) ? { cost: { amount: cost, currency: "USD" } } : {}),
      },
    };
    await writeSnapshot(snapshot, sessionId, version);
  };

  const refresh = () => {
    if (closed) return Promise.resolve();
    refreshRequested = true;
    if (refreshWork) return refreshWork;
    refreshWork = (async () => {
      while (refreshRequested && !closed) {
        refreshRequested = false;
        const sessionId = activeId;
        const version = generation;
        try {
          if (sessionId) await publish(sessionId, version);
          else await clearSnapshot();
        } catch (error) {
          if (version === generation && sessionId === activeId) {
            await clearSnapshot();
            console.warn("herdr metadata: active session refresh failed", error);
          }
        }
        lastRefresh = Date.now();
      }
    })().finally(() => {
      refreshWork = null;
      if (refreshRequested && !closed) void refresh();
    });
    return refreshWork;
  };

  const pollRoute = () => {
    const nextId = activeSessionId(context.ui.router.current());
    if (nextId !== activeId) {
      activeId = nextId;
      generation++;
      lastRefresh = 0;
      return refresh();
    }
    if (nextId && Date.now() - lastRefresh >= HEARTBEAT_MS) return refresh();
    return Promise.resolve();
  };

  const stops = EVENT_TYPES.map(type => context.data.on(type, event => {
    const changedId = event.data.sessionID;
    if (activeId && (!changedId || changedId === activeId)) {
      lastRefresh = 0;
      return refresh();
    }
    return Promise.resolve();
  }));

  await pollRoute();
  const timer = setInterval(() => pollRoute().catch(error => console.warn("herdr metadata: route poll failed", error)), ROUTE_POLL_MS);

  return async () => {
    closed = true;
    generation++;
    clearInterval(timer);
    for (const stop of stops) stop?.();
    await refreshWork?.catch(() => {});
    await clearSnapshot();
  };
}
