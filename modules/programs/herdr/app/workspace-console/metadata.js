const boundedString = (value, length) => typeof value === "string" && value.length > 0 && value.length <= length ? value : null;
const compactNumber = (value) => {
  if (value >= 1_000_000) return `${(Math.round(value / 100_000) / 10).toString()}M`;
  if (value >= 1_000) return `${(Math.round(value / 100) / 10).toString()}K`;
  return String(Math.round(value));
};

/** Validates the versioned snapshot at the adapter boundary. */
export function normalizeMetadata(value) {
  if (!value || value.version !== 1 || !boundedString(value.terminalId, 128) || !value.session) return null;
  const sessionId = boundedString(value.session.sessionId, 256);
  if (!sessionId) return null;
  const modelId = boundedString(value.session.model?.id, 256);
  const model = modelId
    ? {
        id: modelId,
        name: boundedString(value.session.model.name, 128),
        provider: boundedString(value.session.model.provider, 128),
      }
    : null;
  const context = Number.isFinite(value.session.context?.usedTokens) && value.session.context.usedTokens >= 0
    ? {
        limitTokens: Number.isFinite(value.session.context.limitTokens) && value.session.context.limitTokens > 0
          ? value.session.context.limitTokens
          : null,
        usedTokens: value.session.context.usedTokens,
      }
    : null;
  const cost = Number.isFinite(value.session.cost?.amount) && value.session.cost.amount >= 0
    && typeof value.session.cost.currency === "string" && /^[A-Z]{3}$/.test(value.session.cost.currency)
    ? { amount: value.session.cost.amount, currency: value.session.cost.currency }
    : null;
  return {
    version: 1,
    terminalId: value.terminalId,
    updatedAt: boundedString(value.updatedAt, 64),
    session: {
      context,
      cost,
      model,
      sessionId,
      title: boundedString(value.session.title, 256),
    },
  };
}

/** Parses one adapter-written snapshot without letting malformed data break the panel. */
export function parseMetadata(text) {
  try {
    return normalizeMetadata(JSON.parse(text));
  } catch {
    return null;
  }
}

/** Reads the explicitly bound session after validating the terminal address. */
export function metadataForAgent(snapshot, agent) {
  if (!snapshot) return null;
  if (snapshot.terminalId !== agent.address.split("/").at(-1)) return null;
  return snapshot.session;
}

/** Context pressure tones for the row: muted below 60%, warn from 60%, critical from 85%. */
const contextTone = (percent) => percent >= 85 ? "critical" : percent >= 60 ? "warn" : null;

/** Builds the compact row segments (context tinted by pressure) and full tooltip. */
export function metadataDetails(session) {
  if (!session) return null;
  const parts = [];
  const details = [];
  if (session.model) {
    const name = session.model.name || [session.model.provider, session.model.id].filter(Boolean).join("/");
    parts.push({ text: name });
    details.push(`Model: ${name}`);
  }
  if (session.context) {
    const used = compactNumber(session.context.usedTokens);
    if (session.context.limitTokens) {
      const limit = compactNumber(session.context.limitTokens);
      const percent = Math.round(session.context.usedTokens / session.context.limitTokens * 100);
      parts.push({ text: `${percent}% context`, tone: contextTone(percent) });
      details.push(`Context: ${used} / ${limit} tokens (${percent}%)`);
    } else {
      parts.push({ text: `${used} tokens` });
      details.push(`Context: ${used} tokens`);
    }
  }
  if (session.cost) {
    const amount = session.cost.amount.toFixed(2);
    const cost = session.cost.currency === "USD" ? `$${amount}` : `${session.cost.currency} ${amount}`;
    parts.push({ text: cost });
    details.push(`Cost: ${cost}`);
  }
  return parts.length ? { parts, tooltip: details.join("\n") } : null;
}
