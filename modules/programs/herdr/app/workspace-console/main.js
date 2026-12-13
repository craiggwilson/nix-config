import { View, div, svg } from "gpui-kit";
import { h_flex, v_flex } from "gpui-base";
import { agents, terminals, exec, hc, home, readTextFile, run, theme, spaces, shared, setShared } from "herdr";
import { metadataDetails, metadataForAgent, parseMetadata } from "./metadata.js";

const MODES = ["Team", "Asks", "Reviews"];
const modeOf = () => shared("workspace-console.mode") ?? "Team";
const machineOf = (agent) => agent.address.includes("/") ? agent.address.split("/")[0] : null;
const statusColor = (t, status) => t[status] ?? t.dim;
// Urgent agents float to the top of their machine so attention is never a scan.
const RANK = { blocked: 4, done: 3, working: 2, idle: 1 };
const rankOf = (agent) => RANK[agent.status] ?? 0;
// Critty reviews: sessions come from `critty sessions --all --json`; open-comment
// counts only matter while a session can still change (running or stopped).
const REVIEW_OPEN = new Set(["running", "stopped"]);
const reviewAgo = (iso) => {
  const ms = Date.now() - Date.parse(iso);
  if (!Number.isFinite(ms) || ms < 0) return "";
  const mins = Math.floor(ms / 60000);
  if (mins < 1) return "just now";
  if (mins < 60) return `${mins}m ago`;
  const hours = Math.floor(mins / 60);
  if (hours < 24) return `${hours}h ago`;
  return `${Math.floor(hours / 24)}d ago`;
};
const reviewStatusColor = (t, session) => {
  if (session.running) return t.working;
  return { approved: t.done, submitted: t.done, stopped: t.idle,
    "changes-requested": t.accent, feedback: t.accent }[session.status] ?? t.dim;
};
// Context pressure: the panel's own status colors, so the tint reads in every theme.
const toneColor = (t, tone) => tone === "critical" ? t.blocked : tone === "warn" ? t.working : t.muted;
const sessionName = (agent) => {
  const title = (agent.title ?? "").replace(/^\s*OC \| /, "").trim();
  const tab = (agent.tab_name ?? "").trim();
  if (tab && !/^\d+$/.test(tab) && !/^open.?code$/i.test(tab)) return tab;
  return title && title !== agent.program?.name && !/^open.?code$/i.test(title) ? title : "Active session";
};
const agentRuntime = (agent) => agent.app && !/^open.?code$/i.test(agent.app) ? agent.app : null;
const metadataPath = (root, address) => {
  const terminalId = address.split("/").at(-1);
  return /^[A-Za-z0-9._-]+$/.test(terminalId) && terminalId !== "." && terminalId !== ".."
    ? `${root}/.local/state/herdr/agent-metadata/${terminalId}.json`
    : null;
};

export default class WorkspaceConsole extends View {
  init(_props, cx) {
    this.metadata = {};
    this.autoNames = JSON.parse(localStorage.getItem("autoNames") ?? "{}");
    this.homes = new Map();
    this.readingMetadata = false;
    // shortcut: critty state is read on this machine only; add exec {on: machine}
    // per space's machine if reviews ever live on remote cores.
    this.reviews = { sessions: null, comments: {}, error: null };
    this.loadingReviews = false;
    // Which machines can answer right now: agents of a machine that can't are
    // stale last-known states, kept out of the panel entirely.
    this.machineStates = {};
    this.refreshMachineStates(cx);
    cx.timer.every(15000, cx => this.refreshMachineStates(cx));
    this.refreshMetadata(cx);
    cx.timer.every(5000, cx => {
      this.refreshMetadata(cx);
      this.refreshReviews(cx);
    });
  }

  async metadataHome(machine) {
    if (!machine) return home();
    if (this.homes.has(machine)) return this.homes.get(machine);
    const result = await exec("printenv", ["HOME"], { on: machine, timeout: 5000 });
    const root = result.code === 0 ? result.stdout.trim() : "";
    if (root) this.homes.set(machine, root);
    return root || null;
  }

  // hc machine ls is the same source the sidebar's machine heads use: only a
  // connected core's agents are live. A failed read keeps the last known
  // states; a machine the list has never heard of stays (better stale than a
  // blank panel).
  async refreshMachineStates(cx) {
    try {
      const r = await hc(["machine", "ls", "--json"]);
      if (r.code !== 0) return;
      const states = {};
      for (const machine of JSON.parse(r.stdout).machines ?? []) states[machine.name] = machine.state;
      if (JSON.stringify(states) !== JSON.stringify(this.machineStates)) {
        this.machineStates = states;
        cx.notify();
      }
    } catch { /* the next tick retries */ }
  }

  async refreshMetadata(cx) {
    if (this.readingMetadata) return;
    this.readingMetadata = true;
    try {
      const entries = await Promise.all(agents().map(async agent => {
        try {
          const root = await this.metadataHome(machineOf(agent));
          if (!root) return null;
          const path = metadataPath(root, agent.address);
          if (!path) return null;
          const raw = await readTextFile(path, { on: machineOf(agent) });
          const snapshot = raw && parseMetadata(raw);
          return snapshot ? [agent.address, snapshot] : null;
        } catch {
          return null;
        }
      }));
      const next = Object.fromEntries(entries.filter(Boolean));
      if (JSON.stringify(next) !== JSON.stringify(this.metadata)) {
        this.metadata = next;
        cx.notify();
      }
      this.followSessionTitles();
    } finally {
      this.readingMetadata = false;
    }
  }

  followSessionTitles() {
    const leads = new Map();
    for (const agent of agents()) {
      if (!leads.has(agent.tab)) leads.set(agent.tab, agent);
    }
    for (const tab of spaces().flatMap(space => space.tabs)) {
      const agent = leads.get(tab.id);
      if (agent?.program?.key !== "opencode") continue;
      const name = metadataForAgent(this.metadata[agent.address], agent)?.title?.trim();
      if (!name || name === tab.name || (tab.named && tab.name !== this.autoNames[tab.id])) continue;
      run("tab.rename", { id: tab.id, name });
      this.autoNames[tab.id] = name;
      localStorage.setItem("autoNames", JSON.stringify(this.autoNames));
    }
  }

  // The Team card: the agent row with its sub-agent list inside, the way the
  // sidebar's workspace cards nest them.
  teamCard(agent, t, byAddress, depth = 0) {
    return v_flex().id(`console-team-${agent.address}`).flex_none().ml(10 * depth).mb(2).p(4).gap(2)
      .border_1().rounded(10)
      .border_color(agent.focused ? t.accent : t.border)
      .bg(agent.focused ? t.selected : t.surface)
      .hover(el => el.bg(agent.focused ? t.selected : t.raised))
      .children([
        this.agentHeader(agent, t),
        ...this.agentChildren(agent, t, byAddress),
      ]);
  }

  agentHeader(agent, t) {
    const space = spaces().find(item => item.id === agent.space
      && (item.machine ?? null) === machineOf(agent));
    const place = [space?.name ?? agent.space_name ?? "", machineOf(agent) ?? "This computer"].filter(Boolean).join(" · ");
    const runtime = agentRuntime(agent);
    const details = metadataDetails(metadataForAgent(this.metadata[agent.address], agent));
    return h_flex().id(`console-agent-${agent.address}`).min_h(details ? 60 : 48).flex_none()
      .px(7).py(4).gap(10).items_center().rounded(8)
      .hover(el => el.bg(t.hover))
      .on_click(() => this.focus(agent))
      .child(v_flex().flex_1().min_w(0).gap(2)
        .child(div().truncate().text_size(13).font_medium().text_color(t.foreground)
          .tooltip(sessionName(agent)).child(sessionName(agent)))
        .child(div().truncate().text_size(11).text_color(t.dim).tooltip([runtime, place].filter(Boolean).join(" · "))
          .child([runtime, place].filter(Boolean).join(" · ")))
        .when(Boolean(details), el => el.child(h_flex().min_w(0).items_center().text_size(10)
          .tooltip(details.tooltip)
          .children(details.parts.flatMap((part, index) => [
            ...(index > 0 ? [div().flex_none().text_color(t.muted).child(" · ")] : []),
            (index > 0 ? div().flex_none() : div().min_w(0).truncate())
              .text_color(toneColor(t, part.tone)).child(part.text),
          ])))))
      .child(div().flex_none().rounded(6).px(7).py(4).text_size(10.5).text_color(statusColor(t, agent.status))
        .bg(statusColor(t, agent.status) + "20").child(agent.status))
      .child(svg("mods/workspace-chrome/chevron-right.svg").size(12).flex_none().text_color(t.dim));
  }

  focus(agent) {
    // Kept agents have panes; paneless ones (sub-agents, parked) peek over the tab.
    if (agent?.pane) run("pane.focus", { pane: agent.pane });
    else run("terminal.peek", { terminal: agent.address });
  }

  // A child that reports as an agent renders as a nested card; the rest are
  // delegates that peek on click.
  agentChildren(agent, t, byAddress, depth = 0) {
    if (depth > 4) return [];
    const at = agent.address.indexOf("/");
    const rows = [];
    for (const child of this.childOf.get(at === -1 ? agent.address : agent.address.slice(at + 1)) ?? []) {
      const nested = byAddress.get(child.address);
      if (nested) {
        rows.push(this.teamCard(nested, t, byAddress, depth + 1));
      } else {
        rows.push(this.delegateRow(child, t, depth), ...this.agentChildren({ address: child.address }, t, byAddress, depth + 1));
      }
    }
    return rows;
  }

  delegateRow(terminal, t, depth = 0) {
    const rawTitle = terminal.title ?? "";
    const name = (terminal.name ?? "").replace(/^\s*OC \| /, "").trim();
    // Same as the sidebar: the opencode viewer titles its terminal
    // "OC | <session title>" — the task summary — which beats OMO-slim's
    // machine name (o-<session id>). Runtimes without that marker keep the
    // name-first chain.
    const title = /^\s*OC \| /.test(rawTitle) ? rawTitle.replace(/^\s*OC \| /, "").trim() : name;
    const label = title && !/^open.?code$/i.test(title) ? title : terminal.template || "Delegate";
    const bad = terminal.status === "blocked" || terminal.status === "error";
    return h_flex().id(`console-delegate-${terminal.address}`).h(26).flex_none().ml(12 + 14 * depth).mr(2).px(8).gap(6).items_center()
      .rounded(7).bg(t.canvas).text_size(11).text_color(bad ? t.blocked : t.muted)
      .hover(el => el.bg(t.hover).text_color(t.foreground))
      .on_click(() => run("terminal.peek", { terminal: terminal.address }))
      .child(div().text_color(t.dim).child("↳"))
      .child(div().flex_1().min_w(0).truncate().tooltip(label).child(label));
  }

  agentRow(agent, t, ask = false) {
    const space = spaces().find(item => item.id === agent.space
      && (item.machine ?? null) === machineOf(agent));
    const place = [space?.name ?? agent.space_name ?? "", machineOf(agent) ?? "This computer"].filter(Boolean).join(" · ");
    const runtime = agentRuntime(agent);
    const details = metadataDetails(metadataForAgent(this.metadata[agent.address], agent));
    return h_flex().id(`console-${ask ? "ask" : "agent"}-${agent.address}`).min_h(details ? 68 : 58).flex_none()
      .px(11).py(9).gap(10).items_center().rounded(10).border_1().border_color(agent.focused ? t.accent : t.border)
      .bg(agent.focused ? t.selected : t.surface).hover(el => el.bg(t.raised)).on_click(() => this.focus(agent))
      .child(v_flex().flex_1().min_w(0).gap(2)
        .child(div().truncate().text_size(13).font_medium().text_color(t.foreground)
          .tooltip(sessionName(agent)).child(sessionName(agent)))
        .child(div().truncate().text_size(11).text_color(t.dim).tooltip([runtime, place].filter(Boolean).join(" · "))
          .child([runtime, place].filter(Boolean).join(" · ")))
        .when(Boolean(details), el => el.child(h_flex().min_w(0).items_center().text_size(10)
          .tooltip(details.tooltip)
          .children(details.parts.flatMap((part, index) => [
            ...(index > 0 ? [div().flex_none().text_color(t.muted).child(" · ")] : []),
            (index > 0 ? div().flex_none() : div().min_w(0).truncate())
              .text_color(toneColor(t, part.tone)).child(part.text),
          ])))))
      .child(div().flex_none().rounded(6).px(7).py(4).text_size(10.5).text_color(statusColor(t, agent.status))
        .bg(statusColor(t, agent.status) + "20").child(ask ? "Needs attention" : agent.status))
      .child(svg("mods/workspace-chrome/chevron-right.svg").size(12).flex_none().text_color(t.dim));
  }

  // A live critty review reports app=critty over OSC 7501; the herdr-app
  // launcher names its tab "Critty". Prefer the agent's pane, fall back to
  // the tab when the review terminal reports no status.
  crittyTarget() {
    const agent = agents().find(item => item.app === "critty" && item.pane);
    if (agent) return () => run("pane.focus", { pane: agent.pane });
    const tab = spaces().flatMap(space => space.tabs).find(item => item.name === "Critty");
    return tab ? () => run("tab.select", { id: tab.id }) : null;
  }

  async refreshReviews(cx) {
    // Only the visible mode pays for the CLI round-trips.
    if (modeOf() !== "Reviews" || this.loadingReviews) return;
    this.loadingReviews = true;
    try {
      const result = await exec("critty", ["sessions", "--all", "--json"], { timeout: 8000 });
      if (result.code !== 0) {
        const detail = (result.stderr || "").trim().split("\n")[0] || "critty failed";
        this.reviews = { ...this.reviews, error: detail };
        cx.notify();
        return;
      }
      let sessions = [];
      try { sessions = JSON.parse(result.stdout) ?? []; } catch { sessions = []; }
      const open = sessions.filter(session => REVIEW_OPEN.has(session.status) || session.running).slice(0, 12);
      const comments = {};
      await Promise.all(open.map(async session => {
        try {
          const found = await exec("critty", ["comments", "--session", session.key, "--json"], { timeout: 8000 });
          if (found.code === 0) comments[session.key] = (JSON.parse(found.stdout) ?? []).length;
        } catch { /* leave this session's count unknown */ }
      }));
      this.reviews = { sessions, comments, error: null };
      cx.notify();
    } finally {
      this.loadingReviews = false;
    }
  }

  reviewRow(session, t) {
    const open = this.reviews.comments[session.key] ?? null;
    const color = reviewStatusColor(t, session);
    const focus = session.running ? this.crittyTarget() : null;
    const resume = !session.running && session.status === "stopped"
      ? () => run("terminal.open", { argv: ["critty", "sessions", "resume", session.key], name: `Critty · ${session.project_name}` })
      : null;
    const action = focus ?? resume;
    return h_flex().id(`console-review-${session.key}`).min_h(52).flex_none()
      .px(11).py(8).gap(10).items_center().rounded(10).border_1().border_color(t.border)
      .bg(t.surface).hover(el => el.bg(t.raised))
      .when(Boolean(action), el => el.on_click(action))
      .child(v_flex().flex_1().min_w(0).gap(2)
        .child(h_flex().min_w(0).items_center().gap(6)
          .child(div().truncate().text_size(13).font_medium().text_color(t.foreground)
            .tooltip(session.project_name).child(session.project_name))
          .when(Boolean(session.round), el => el.child(div().flex_none().text_size(10).text_color(t.dim)
            .child(`round ${session.round}`))))
        .child(h_flex().min_w(0).items_center().gap(6).text_size(11)
          .child(div().flex_none().text_color(t.dim).child(reviewAgo(session.started_at)))
          .when(open !== null && open > 0, el => el.child(div().flex_none().rounded(4).px(5).text_size(10)
            .text_color(t.blocked).bg(t.blocked + "20").child(`${open} open`)))
          .when(Boolean(session.verdict) && !session.running, el => el
            .child(div().flex_none().text_color(t.dim).child(session.verdict)))))
      .child(div().flex_none().rounded(6).px(7).py(4).text_size(10.5).text_color(color)
        .bg(color + "20").child(session.running ? "running" : session.status))
      .when(Boolean(action), el => el.child(svg("mods/workspace-chrome/chevron-right.svg").size(12).flex_none().text_color(t.dim)));
  }

  reviewsBody(t) {
    const { sessions, error } = this.reviews;
    if (error) return v_flex().flex_1().min_h(0).px(12).py(11)
      .child(div().px(11).py(9).rounded(9).bg(t.surface).border_1().border_color(t.blocked)
        .text_size(11).text_color(t.blocked).child(`critty unavailable: ${error}`));
    if (!sessions) return v_flex().flex_1().min_h(0).px(12).py(11)
      .child(div().px(11).py(9).rounded(9).bg(t.surface).border_1().border_color(t.border)
        .text_size(11).text_color(t.dim).child("Loading reviews…"));
    const live = sessions.filter(session => session.running || session.status === "running");
    const paused = sessions.filter(session => !live.includes(session) && session.status === "stopped");
    const startedAt = (session) => {
      const ms = Date.parse(session.started_at);
      return Number.isFinite(ms) ? ms : 0;
    };
    const finished = sessions
      .filter(session => !live.includes(session) && !paused.includes(session))
      .sort((a, b) => startedAt(b) - startedAt(a))
      .slice(0, 8);
    const section = (label, members) => members.length === 0 ? null : v_flex().flex_none().gap(7)
      .child(h_flex().px(3).gap(6).items_center().text_size(10.5).font_semibold().text_color(t.dim)
        .child(div().child(label)).child(div().flex_1()).child(div().child(String(members.length))))
      .children(members.map(session => this.reviewRow(session, t)));
    const sections = [
      section("Live", live),
      section("Paused", paused),
      section("Finished", finished),
    ].filter(Boolean);
    return v_flex().flex_1().min_h(0).px(12).py(11).gap(10).overflow_y_scrollbar().mode("always")
      .when(sessions.length === 0, body => body.child(v_flex().min_h(100).items_center().justify_center().gap(6)
        .rounded(10).bg(t.surface).border_1().border_color(t.border)
        .child(svg("mods/workspace-chrome/check.svg").size(20).text_color(t.done))
        .child(div().text_size(12).text_color(t.dim).child("No saved critty reviews."))))
      .children(sections);
  }

  render() {
    const t = theme();
    const mode = modeOf();
    // Agents of a machine that can't answer are stale last-known states: out.
    const all = agents().filter(agent => {
      const machine = machineOf(agent);
      return !machine || !(machine in this.machineStates) || this.machineStates[machine] === "connected";
    });
    // Sub-agent terminals per parent, from the live tree — the same nested
    // list the sidebar shows. Remote terminals parent to the core-local id,
    // so match on the id without the machine prefix.
    this.childOf = new Map();
    for (const terminal of terminals().filter(item => item.state === "live")) {
      if (!terminal.parent) continue;
      const at = terminal.parent.indexOf("/");
      const key = at === -1 ? terminal.parent : terminal.parent.slice(at + 1);
      const list = this.childOf.get(key) ?? [];
      list.push(terminal);
      this.childOf.set(key, list);
    }
    const byAddress = new Map(all.map(agent => [agent.address, agent]));
    const terminalOf = new Map(terminals().filter(item => item.state === "live").map(item => [item.address, item]));
    // Agents whose terminal is a child of another known agent render nested
    // inside that agent's card, not as their own top-level entry.
    const nestedAgents = new Set(all.filter(agent => {
      const parent = terminalOf.get(agent.address)?.parent;
      return parent && byAddress.has(parent);
    }).map(agent => agent.address));
    const sorted = [...all].sort((a, b) => (machineOf(a) ?? "").localeCompare(machineOf(b) ?? "")
      || rankOf(b) - rankOf(a)
      || (b.seq ?? 0) - (a.seq ?? 0) // same rank: most recently changed first (MRU)
      || (a.space_name ?? "").localeCompare(b.space_name ?? "") || sessionName(a).localeCompare(sessionName(b)));
    const asks = sorted.filter(agent => agent.status === "blocked");
    // Reviews badge: live reviews plus paused ones with threads still open.
    const reviewNeeds = (this.reviews.sessions ?? []).filter(session =>
      session.running || session.status === "running"
      || (session.status === "stopped" && (this.reviews.comments[session.key] ?? 0) > 0)).length;
    const groups = mode === "Team"
      ? [...new Set(sorted.map(agent => machineOf(agent) ?? ""))].map(machine => ({
          machine: machine || null,
          members: sorted.filter(agent => (machineOf(agent) ?? "") === machine),
        }))
      : [];

    return v_flex().size_full().min_h(0).bg(t.canvas).text_color(t.foreground)
      .child(h_flex().h(48).flex_none().px(14).gap(7).items_center().border_b(1).border_color(t.border)
        .children(MODES.map(name => {
          const count = name === "Asks" ? asks.length : name === "Reviews" ? reviewNeeds : 0;
          // Highlight a mode button while it has something needing attention.
          const alert = count > 0;
          const alertColor = name === "Asks" ? t.blocked : t.working;
          return h_flex().id(`console-mode-${name.toLowerCase()}`).h(27).px(9).gap(5).items_center().rounded(6)
            .border_1().border_color(mode === name ? t.accent : alert ? alertColor : t.border)
            .text_size(11.5).text_color(mode === name ? t.foreground : alert ? alertColor : t.dim)
            .when(mode === name, el => el.bg(t.selected))
            .when(mode !== name && !alert, el => el.bg(t.surface).hover(s => s.bg(t.hover)))
            .when(mode !== name && alert, el => el.bg(alertColor + "1a").hover(s => s.bg(alertColor + "2e")))
            .on_click((_event, cx) => {
              setShared("workspace-console.mode", name);
              if (name === "Reviews") this.refreshReviews(cx);
            })
            .child(name)
            .when(alert, el => el.child(div().rounded(4).px(4).h(15).flex().items_center().justify_center()
              .text_size(10).font_semibold().bg(alertColor + "33").text_color(alertColor).child(String(count))));
        }))
        .child(div().flex_1())
        .child(div().text_size(10.5).text_color(t.dim).child(mode === "Asks" ? `${asks.length} needs attention`
          : mode === "Reviews" ? `${(this.reviews.sessions ?? []).length} reviews` : `${all.length} agents`)))
      .when(mode === "Asks", el => el.child(v_flex().flex_1().min_h(0).px(12).py(11).gap(9).overflow_y_scrollbar().mode("always")
        .when(asks.length > 0, body => body.child(div().px(11).py(9).rounded(9).bg(t.surface).border_1().border_color(t.border)
          .text_size(11).text_color(t.dim)
          .child("Blocked status only. Herdr does not expose the question text here; focus a session to respond.")))
        .when(asks.length === 0, body => body.child(v_flex().min_h(100).items_center().justify_center().gap(6)
          .rounded(10).bg(t.surface).border_1().border_color(t.border)
          .child(svg("mods/workspace-chrome/check.svg").size(20).text_color(t.done))
          .child(div().text_size(12).text_color(t.dim).child("No agents are blocked."))))
        .children(asks.map(agent => this.agentRow(agent, t, true)))))
      .when(mode === "Team", el => el.child(v_flex().flex_1().min_h(0).px(12).py(11).gap(10).overflow_y_scrollbar().mode("always")
        .when(all.length === 0, body => body.child(v_flex().min_h(100).items_center().justify_center()
          .rounded(10).bg(t.surface).border_1().border_color(t.border)
          .child(div().text_size(12).text_color(t.dim).child("No active agents."))))
        .children(groups.flatMap(group => [
          h_flex().id(`console-machine-${group.machine ?? "local"}`).h(23).flex_none().px(3).gap(6).items_center()
            .text_size(10.5).font_semibold().text_color(t.dim)
            .child(svg(`mods/workspace-chrome/${group.machine ? "server" : "monitor"}.svg`).size(12).flex_none())
            .child(div().flex_1().child(group.machine ?? "This computer"))
            .child(div().text_size(10).child(String(group.members.length))),
          ...group.members.filter(agent => !nestedAgents.has(agent.address)).flatMap(agent => [
            this.teamCard(agent, t, byAddress),
          ]),
        ]))))
      .when(mode === "Reviews", el => el.child(this.reviewsBody(t)));
  }
}
