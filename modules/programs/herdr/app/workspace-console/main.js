import { View, div, svg } from "gpui-kit";
import { h_flex, v_flex } from "gpui-base";
import { agents, exec, home, readTextFile, run, theme, spaces, shared, setShared } from "herdr";
import { metadataDetails, metadataForAgent, parseMetadata } from "./metadata.js";

const MODES = ["Team", "Asks"];
const modeOf = () => shared("workspace-console.mode") === "Asks" ? "Asks" : "Team";
const machineOf = (agent) => agent.address.includes("/") ? agent.address.split("/")[0] : null;
const statusColor = (t, status) => t[status] ?? t.dim;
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
    this.refreshMetadata(cx);
    cx.timer.every(5000, cx => this.refreshMetadata(cx));
  }

  async metadataHome(machine) {
    if (!machine) return home();
    if (this.homes.has(machine)) return this.homes.get(machine);
    const result = await exec("printenv", ["HOME"], { on: machine, timeout: 5000 });
    const root = result.code === 0 ? result.stdout.trim() : "";
    if (root) this.homes.set(machine, root);
    return root || null;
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

  focus(agent) {
    if (agent?.pane) run("pane.focus", { pane: agent.pane });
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

  render() {
    const t = theme();
    const mode = modeOf();
    const all = agents();
    const sorted = [...all].sort((a, b) => (machineOf(a) ?? "").localeCompare(machineOf(b) ?? "")
      || (a.space_name ?? "").localeCompare(b.space_name ?? "") || sessionName(a).localeCompare(sessionName(b)));
    const asks = sorted.filter(agent => agent.status === "blocked");
    const groups = mode === "Team"
      ? [...new Set(sorted.map(agent => machineOf(agent) ?? ""))].map(machine => ({
          machine: machine || null,
          members: sorted.filter(agent => (machineOf(agent) ?? "") === machine),
        }))
      : [];

    return v_flex().size_full().min_h(0).bg(t.canvas).text_color(t.foreground)
      .child(h_flex().h(48).flex_none().px(14).gap(7).items_center().border_b(1).border_color(t.border)
        .children(MODES.map(name => h_flex().id(`console-mode-${name.toLowerCase()}`).h(27).px(9).items_center().rounded(6)
          .border_1().border_color(mode === name ? t.accent : t.border)
          .text_size(11.5).text_color(mode === name ? t.foreground : t.dim)
          .when(mode === name, el => el.bg(t.selected))
          .when(mode !== name, el => el.bg(t.surface).hover(s => s.bg(t.hover)))
          .on_click(() => setShared("workspace-console.mode", name)).child(name)))
        .child(div().flex_1())
        .child(div().text_size(10.5).text_color(t.dim).child(mode === "Asks" ? `${asks.length} needs attention` : `${all.length} agents`)))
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
          ...group.members.map(agent => this.agentRow(agent, t)),
        ]))));
  }
}
