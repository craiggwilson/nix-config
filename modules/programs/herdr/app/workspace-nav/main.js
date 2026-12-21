// Workspace spaces: stable colored avatars, worktrees under their checkout,
// grouped by machine when more than one is known. Folder grouping is one shared
// blob keyed by machine: every window on this machine reads it fresh, so a
// change shows up everywhere the moment it is made. Across machines the blob
// is a cache — each machine's own file is the source of truth for its section
// (see sync.js). After a space's name, the repo its first
// terminal is in now, only where unusual: branch, ahead/behind. Agent state
// lives in the agents list, not here. Click to switch, right-click for its
// menu, drag to reorder.

import { View, div, svg } from "gpui-kit";
import { v_flex, h_flex, InputState, Input } from "gpui-base";
import { agents, terminals, spaces, machines, panes, run, openOverlay, closeOverlay, exec, hc, theme, shared, setShared, watchFolder, window, layout, readTextFile, appHome, writeTextFile, props, checking } from "herdr";
import { folderOwner } from "./ownership.js";
import { FILE, assignmentKeys, resolveAssignment, normalizeAssignments, sameSection } from "./sync.js";

function find(node, id) {
  if (node?.id === id) return node;
  for (const child of node?.children ?? []) {
    const found = find(child, id);
    if (found) return found;
  }
  return null;
}

// The sidebar's rail goes by its width, not a flag: dragging its edge narrows it too.
const narrow = () => (find(layout(), "sidebar")?.size?.px ?? Infinity) < 160;

// Where a space is now: its first terminal's live folder, else where it was made.
// `ps`: panes(), read once by the caller (each read copies every pane).
function place(s, ps) {
  const tabs = new Set((s.tabs ?? []).map((c) => c.id));
  return ps.find((p) => tabs.has(p.tab) && p.cwd)?.cwd || s.folder;
}
const rowHeight = ({ tree }) => (tree ? 27 : 32);
const RAIL_CELL = 32;
const railCell = (el) => h_flex().flex_none().justify_center().child(el);
const where = (s, ps) => JSON.stringify([s.machine ?? null, place(s, ps)]);
const base = (path) => path.replace(/\/+$/, "").split("/").pop();
// Changes made outside Herdr (an editor's save, a commit in another app): looked
// for this often, in repos the list shows, while the window is in front.
const FALLBACK = 60000;

// What a stored color name looks like on an avatar (the same in every mod
// that draws space avatars): one strong color per hue, light and dark alike.
const MARK = { ansi6: "#22a99a", ansi3: "#e3814f", ansi4: "#5b8def", ansi5: "#8b7cf6", ansi2: "#3fae6a", ansi1: "#d9649a" };
const SECTIONS = "workspace-nav.sections"; // every machine's folders and assignments, keyed by machine
const FOLDED_FOLDERS = "workspace-nav.folders.folded";
const UNFILED = "__unfiled__";
const machineKey = (machine) => machine ?? "";
// A space files under its own id — the one key unique to it. Filing under the
// checkout folder instead makes every space started in one directory a
// bundle: moving any of them moves them all.
const spaceKey = (space) => space.id;
const emptyNavState = () => ({ folders: [], assignments: {} });
const agentSession = (agent) => {
  const tab = (agent.tab_name ?? "").trim();
  const title = (agent.title ?? "").replace(/^\s*OC \| /, "").trim();
  if (tab && !/^\d+$/.test(tab) && !/^open.?code$/i.test(tab)) return tab;
  return title && title !== agent.program?.name && !/^open.?code$/i.test(title) ? title : "Active session";
};
const agentRuntime = (agent) => agent.app && !/^open.?code$/i.test(agent.app) ? agent.app : null;

// A space speaks up only when something in it needs you.
export function glyph(status) {
  return status === "blocked" || status === "done" ? "●" : "·";
}

export function tone(t, status) {
  return t[status] ?? t.unknown;
}

export default class Spaces extends View {
  init(_props, cx) {
    if (props()?.folderDialog) {
      this.initFolderDialog(cx);
      return;
    }
    this.git = {}; // where() -> { name, branch, ahead, behind, repo, linked }, null: not a repo
    this.checked = {}; // where() -> when it was last looked at
    this.unsure = new Set(); // where()s git couldn't answer for (a machine away)
    this.pending = new Set(); // where()s to look at next
    this.busy = {}; // pane -> an agent working or a program in front of its shell
    this.ready = {}; // machine -> its layout was readable at the last look
    this.at = {}; // space -> its where() at the last look
    this.watching = new Set(); // local repos' git folders
    // Spaces made while this runs wait (at most a moment) for their git, so a
    // worktree appears under its repo instead of jumping there.
    this.shown = new Set(spaces().map((s) => s.id));
    this.born = {};
    this.pressed = null;
    this.over = null;
    this.pressedFolder = null;
    this.overFolder = null;
    this.hoveredSpace = null;
    this.hoveredFolder = null;
    this.foldedFolders = new Set(JSON.parse(localStorage.getItem(FOLDED_FOLDERS) ?? "[]"));
    // OMO-slim's sub-agent panes: parked on sight (see checkNew).
    this.parking = new Set();
    this.paneSeen = {};
    this.machines = [];
    // Section replication (see sync.js): last-write stamps per machine key and
    // remote sections whose push to the owner has not landed yet.
    this.stamps = {};
    // Distinct from `pending` (the git-check queue): same name clobbered the
    // Set and killed refreshGit on its first call.
    this.syncPending = {};
    this.syncing = false;
    this.reconnecting = JSON.parse(localStorage.getItem("machines.reconnecting") ?? "{}");
    for (const state of Object.values(this.reconnecting)) state.busy = false;
    this.folded = new Set(JSON.parse(localStorage.getItem("machines.folded") ?? "[]"));
    this.refreshMachines(cx);
    cx.timer.every(15000, cx => this.refreshMachines(cx));
    // Refresh only when the refs could have changed (see `due`).
    cx.timer.every(250, (cx) => this.checkNew(cx));
  }

  initFolderDialog() {
    const p = props();
    this.folderText = p.name ?? "";
    if (p.folderDialog === "create" || p.folderDialog === "rename") {
      this.input = InputState.new({ value: this.folderText, placeholder: "Folder name" });
      this.input.on("change", (_e, cx) => { this.folderText = this.input.value(); this.error = ""; cx.notify(); });
      this.input.on("submit", (_e, cx) => this.saveFolder(cx));
      this.input.focus();
    }
  }

  section(m) {
    const state = (shared(SECTIONS) ?? {})[machineKey(m)];
    return state && Array.isArray(state.folders) && state.assignments && !Array.isArray(state.assignments)
      ? state : emptyNavState();
  }

  // Read-modify-write against the shared blob: a dialog and the sidebar can
  // never hold different arrangements, and setShared re-renders every window.
  saveSection(m, state) {
    if (checking()) return;
    setShared(SECTIONS, { ...(shared(SECTIONS) ?? {}), [machineKey(m)]: state });
    this.syncSave(m, state);
  }

  // Persist a mutation where its owner lives: this machine's section goes to
  // its canonical file; a remote section is pushed to the owner's file,
  // queued (this.syncPending) until the owner answers. The tick retries the queue
  // and reconciles the local file, so a failed write is never lost.
  syncSave(m, state) {
    const key = machineKey(m);
    const at = Date.now();
    this.stamps[key] = at;
    if (m === null) {
      this.writeLocal(state, at);
      return;
    }
    this.syncPending[key] = { section: state, at };
    this.pushSection(m);
  }

  localFile() {
    return `${appHome()}/${FILE.split("/").pop()}`;
  }

  async writeLocal(section, at) {
    const path = this.localFile();
    const text = JSON.stringify({ version: 1, updatedAt: at, section });
    // writeTextFile is a compare-and-swap: a peer's push landing between the
    // read and the write rejects it. Retry once against the fresh snapshot.
    for (let attempt = 0; attempt < 2; attempt += 1) {
      let expected = null;
      try { expected = await readTextFile(path); } catch { expected = null; }
      try { await writeTextFile(path, text, expected); return; } catch { /* stale snapshot */ }
    }
    console.warn("workspace-nav: local sections file write rejected; the next tick reconciles it");
  }

  // One pass per tick, from refreshMachines: reconcile this machine's file,
  // then for every connected peer push a queued edit or adopt a newer file.
  // An unreachable machine keeps its cache and queue; the next tick tries again.
  async syncSections() {
    if (checking() || this.syncing) return;
    this.syncing = true;
    try {
      try { await this.reconcileLocal(); } catch { /* local file hiccup: peers still sync this tick */ }
      for (const machine of this.machines) {
        if (machine.state !== "connected") continue;
        const key = machineKey(machine.name);
        try {
          if (this.syncPending[key]) await this.pushSection(machine.name);
          else await this.pullRemote(machine.name);
        } catch { /* the machine went away mid-tick: nothing lost, retry later */ }
      }
    } finally {
      this.syncing = false;
    }
  }

  // This machine's canonical file: seeded from the cache on first run,
  // rewritten when the cache is newer than the file, adopted when a peer
  // pushed a newer one (a remote edit of this machine's section).
  async reconcileLocal() {
    const text = await readTextFile(this.localFile());
    const file = text ? JSON.parse(text) : null;
    const cache = (shared(SECTIONS) ?? {})[machineKey(null)];
    if (!file) {
      if (cache) await this.writeLocal(cache, this.stamps[machineKey(null)] ?? Date.now());
      return;
    }
    if ((this.stamps[machineKey(null)] ?? 0) < file.updatedAt) {
      this.stamps[machineKey(null)] = file.updatedAt;
      if (!sameSection(cache, file.section)) {
        setShared(SECTIONS, { ...(shared(SECTIONS) ?? {}), [machineKey(null)]: file.section });
      }
    } else if (cache && !sameSection(cache, file.section)) {
      await this.writeLocal(cache, this.stamps[machineKey(null)] ?? Date.now());
    }
  }

  async pullRemote(machine) {
    const key = machineKey(machine);
    if (this.syncPending[key]) return; // the queued edit is newer than anything the owner can show yet
    const r = await exec("sh", ["-c", `cat ${FILE} 2>/dev/null`], { on: machine, timeout: 15000 });
    if (r.code !== 0 || !r.stdout) return; // no file on the owner yet: keep the cache
    const file = JSON.parse(r.stdout);
    const cache = (shared(SECTIONS) ?? {})[key];
    if ((this.stamps[key] ?? 0) < file.updatedAt) {
      this.stamps[key] = file.updatedAt;
      if (!sameSection(cache, file.section)) {
        setShared(SECTIONS, { ...(shared(SECTIONS) ?? {}), [key]: file.section });
      }
    }
  }

  async pushSection(machine) {
    const key = machineKey(machine);
    const job = this.syncPending[key];
    if (!job) return;
    const payload = JSON.stringify({
      version: 1,
      updatedAt: job.at,
      section: {
        folders: job.section.folders ?? [],
        assignments: normalizeAssignments(machine, job.section.assignments ?? {}),
      },
    });
    // Single-quote escape; mkdir+tmp+mv keeps the owner's readers off a
    // partial file and works before the owner ever ran this mod.
    const dir = FILE.slice(0, FILE.lastIndexOf("/"));
    const cmd = `mkdir -p ${dir} && printf %s '${payload.split("'").join("'\\''")}' > ${FILE}.next && mv ${FILE}.next ${FILE}`;
    const r = await exec("sh", ["-c", cmd], { on: machine, timeout: 15000 });
    if (r.code === 0) delete this.syncPending[key];
    // Non-zero or rejected (owner away): the job stays queued for the next tick.
  }

  // One-time carry-over from the file model: the arrangement it kept in the
  // localStorage mirror moves into the shared blob, then the mirror goes.
  seedSections() {
    if (checking() || shared(SECTIONS)) return;
    let mirror;
    try { mirror = JSON.parse(localStorage.getItem(SECTIONS) ?? "{}"); } catch { mirror = {}; }
    localStorage.removeItem(SECTIONS);
    setShared(SECTIONS, mirror);
  }

  saveFolder(cx) {
    const p = props();
    const name = this.folderText.trim();
    if (!name) { this.error = "Enter a folder name."; cx.notify(); return; }
    const m = p.machine ?? null;
    const state = this.section(m);
    const duplicate = state.folders.some(folder => folder.id !== p.folderId
      && folder.name.toLocaleLowerCase() === name.toLocaleLowerCase());
    if (duplicate) { this.error = "A folder with that name already exists on this machine."; cx.notify(); return; }
    if (p.folderDialog === "create") {
      state.folders.push({ id: `folder-${Date.now().toString(36)}`, machine: m, name });
    } else {
      const folder = state.folders.find(item => item.id === p.folderId);
      if (!folder) { this.error = "That folder no longer exists."; cx.notify(); return; }
      folder.name = name;
    }
    this.saveSection(m, state);
    closeOverlay(p.overlay);
  }

  moveSpace(spaceId, folderId) {
    const space = spaces().find(item => item.id === spaceId);
    if (!space) return;
    const state = this.section(space.machine ?? null);
    if (folderId !== UNFILED && !state.folders.some(item => item.id === folderId)) return;
    const key = spaceKey(space);
    // Every form of this space's assignment goes (qualified and owner-plain),
    // so an unfiled or moved space never resurrects from a stale key.
    for (const stale of assignmentKeys(space)) delete state.assignments[stale];
    if (folderId === UNFILED) delete state.assignments[key];
    else state.assignments[key] = folderId;
    this.saveSection(space.machine ?? null, state);
  }

  deleteFolder(folderId, machine) {
    const state = this.section(machine ?? null);
    state.folders = state.folders.filter(folder => folder.id !== folderId);
    for (const [key, id] of Object.entries(state.assignments)) if (id === folderId) delete state.assignments[key];
    this.saveSection(machine ?? null, state);
    closeOverlay(props().overlay);
  }

  openFolderDialog(folderDialog, values = {}) {
    openOverlay({ mod: "workspace-nav", kind: "dialog", width: 360, height: folderDialog === "move" ? 360 : 220,
      props: { folderDialog, ...values } });
  }

  dialogButton(id, label, t, action, primary = false) {
    return h_flex().id(id).h(32).px(12).items_center().justify_center().rounded(7)
      .border_1().border_color(primary ? t.accent : t.border).bg(primary ? t.selected : t.raised)
      .text_size(12).text_color(t.foreground).cursor_pointer().hover(el => el.bg(t.hover))
      .on_click(action).child(label);
  }

  folderDialog(t) {
    const p = props();
    const close = () => closeOverlay(p.overlay);
    const space = p.folderDialog === "move" ? spaces().find(item => item.id === p.spaceId) : null;
    const machine = space ? space.machine : p.machine;
    const state = this.section(machine ?? null);
    const machineFolders = state.folders;
    if (p.folderDialog === "move") {
      if (!space) return v_flex().p(16).child("This space is no longer available.");
      const choose = (folderId) => { this.moveSpace(space.id, folderId); close(); };
      return v_flex().w_full().h_full().p(14).gap(7).bg(t.popover).text_color(t.foreground)
        .child(div().pb(3).text_size(14).font_semibold().child(`Move ${space.name}`))
        .children([
          h_flex().id("folder-choice-unfiled").h(30).px(8).items_center().rounded(6).hover(el => el.bg(t.hover))
            .on_click(() => choose(UNFILED)).child("Unfiled"),
          ...machineFolders.map(folder => h_flex().id(`folder-choice-${folder.id}`).h(30).px(8).items_center().rounded(6).hover(el => el.bg(t.hover))
            .on_click(() => choose(folder.id)).child(`▰  ${folder.name}`)),
          this.dialogButton("folder-choice-new", "＋ New folder…", t, () => { close(); this.openFolderDialog("create", { machine: space.machine }); }),
        ]);
    }
    if (p.folderDialog === "actions") {
      const folder = machineFolders.find(item => item.id === p.folderId);
      if (!folder) return v_flex().p(16).child("That folder no longer exists.");
      const rename = () => { close(); this.openFolderDialog("rename", { machine: p.machine, folderId: folder.id, name: folder.name }); };
      const live = spaces().filter(s => (s.machine ?? null) === (machine ?? null));
      const count = live.filter(space => resolveAssignment(state.assignments, space) === folder.id).length;
      return v_flex().w_full().h_full().p(14).gap(9).bg(t.popover).text_color(t.foreground)
        .child(div().text_size(14).font_semibold().child(folder.name))
        .child(this.dialogButton("folder-rename", "Rename folder…", t, rename))
        .child(this.dialogButton("folder-delete", `Delete folder · move ${count} spaces to Unfiled`, t, () => this.deleteFolder(folder.id, p.machine)))
        .child(this.dialogButton("folder-cancel", "Close", t, close));
    }
    const title = p.folderDialog === "create" ? "New folder" : "Rename folder";
    const save = (_e, cx) => this.saveFolder(cx);
    const input = this.input;
    return v_flex().w_full().h_full().p(16).gap(10).bg(t.popover).text_color(t.foreground)
      .child(div().text_size(14).font_semibold().child(title))
      .child(div().text_size(11).text_color(t.dim).child(`On ${p.machine ?? "This computer"}`))
      .child(Input.new(input).h(34).px(9).rounded(7).border_1().border_color(this.error ? t.blocked : t.input).bg(t.background).text_color(t.foreground))
      .when(Boolean(this.error), el => el.child(div().text_size(11).text_color(t.blocked).child(this.error)))
      .child(h_flex().pt(3).gap(8).justify_end()
        .child(this.dialogButton("folder-cancel", "Cancel", t, close))
        .child(this.dialogButton("folder-save", "Save", t, save, true)));
  }

  checkNew(cx) {
    const now = Date.now();
    this.seedSections();
    const sp = spaces();
    const ps = panes();
    this.parkSubagentPanes(now, ps);
    for (const s of sp) if (!this.shown.has(s.id)) this.born[s.id] ??= now;
    const due = this.due(now, sp, ps);
    if (due.size) this.refreshGit(due, cx);
    if (sp.some((s) => !this.shown.has(s.id)) || this.orderingDue(now)) cx.notify();
  }

  // OMO-slim keeps its sub-agent terminals into panes; they belong in the
  // lists, not the grid. Park each one (the pane goes, the terminal keeps
  // running and stays listed under its parent — clicking peeks). The 10s
  // delay matters: OMO verifies the pane for ~2s after keeping it and kills
  // the sub-agent when that check fails, so parking earlier is lethal.
  parkSubagentPanes(now, ps) {
    for (const terminal of terminals()) {
      if (!terminal.parent || this.parking.has(terminal.address)) continue;
      if (!ps.some((p) => p.terminal === terminal.address)) {
        delete this.paneSeen[terminal.address];
        continue;
      }
      const seen = (this.paneSeen[terminal.address] ??= now);
      if (now - seen < 10000) continue;
      this.parking.add(terminal.address);
      run("terminal.park", { terminal: terminal.address });
    }
  }

  // Places whose git could have changed: new ones (a new space, a cd), where a
  // command or an agent's turn just ended (a checkout, a commit, edits), those on
  // a machine that is back, and repos in view whose fallback is due.
  due(now, sp, ps) {
    // Moved there: what it knew of that place may be old.
    const at = {};
    for (const s of sp) at[s.id] = where(s, ps);
    const keys = new Set(Object.values(at).filter((k) => JSON.parse(k)[1]));
    const due = new Set([...keys].filter((k) => !(k in this.git)));
    for (const [id, k] of Object.entries(at)) if (this.at[id] && this.at[id] !== k && keys.has(k)) due.add(k);
    this.at = at;
    const spaceOf = {};
    for (const s of sp) for (const t of s.tabs ?? []) spaceOf[t.id] = s;
    const busy = {};
    for (const p of ps) {
      if (!p.terminal || !spaceOf[p.tab]) continue;
      busy[p.pane] = p.status === "working" || !(p.program?.shell || p.program?.agent);
      if (this.busy[p.pane] && !busy[p.pane]) this.sameRepo(at[spaceOf[p.tab].id], keys).forEach((k) => due.add(k));
    }
    this.busy = busy;
    for (const m of machines()) {
      const ready = m.layout === "ready";
      if (ready && this.ready[m.name] === false) for (const k of keys) if (JSON.parse(k)[0] === m.name) due.add(k);
      this.ready[m.name] = ready;
    }
    if (window().active) {
      for (const k of keys) {
        const asks = this.git[k] || this.unsure.has(k);
        if (asks && !this.folded.has(JSON.parse(k)[0]) && now - (this.checked[k] ?? 0) > FALLBACK) due.add(k);
      }
    }
    return due;
  }

  // `key` and the other places in its repo (a commit there moves their ahead/behind).
  sameRepo(key, keys) {
    const repo = this.git[key]?.repo;
    return [key, ...(repo ? [...keys].filter((k) => this.git[k]?.repo === repo) : [])];
  }

  refreshMachines(cx) {
    cx.spawn(async cx => {
      try { const r = await hc(["machine", "ls", "--json"]); if (r.code === 0) this.machines = (JSON.parse(r.stdout).machines ?? []).filter((m) => !m.temporary); } catch {}
      // Sections of machines no longer configured would render as ghosts.
      const known = new Set(this.machines.map((m) => m.name));
      const all = shared(SECTIONS) ?? {};
      const kept = Object.fromEntries(Object.entries(all)
        .filter(([key]) => !key || known.has(key) || this.reconnecting[key]));
      if (Object.keys(kept).length !== Object.keys(all).length) setShared(SECTIONS, kept);
      this.syncSections().catch(() => {});
      cx.notify();
    });
  }

  rebuilt(machine) {
    return machine?.state === "unreachable" && /^a different core answers there \("[^"]+"\)$/.test(machine.why ?? "");
  }

  reconnect(machine, cx) {
    const name = machine.name;
    if (this.reconnecting[name]?.busy) return;
    const state = this.reconnecting[name] ??= { machine, removed: false };
    state.busy = true;
    state.error = null;
    localStorage.setItem("machines.reconnecting", JSON.stringify(this.reconnecting));
    cx.notify();
    cx.spawn(async cx => {
      try {
        const ask = async args => {
          const r = await hc([...args, "--json"]);
          if (r.code !== 0) {
            let error;
            try { error = JSON.parse(r.stdout || r.stderr).error?.message; } catch {}
            throw new Error(error || r.stderr || r.stdout || "Couldn't connect.");
          }
        };
        if (!state.removed) {
          await ask(["machine", "rm", name]);
          state.removed = true;
          localStorage.setItem("machines.reconnecting", JSON.stringify(this.reconnecting));
        }
        const args = ["machine", "add"];
        if (machine.via) args.push("--via", machine.target);
        else args.push(machine.target);
        args.push("--name", name);
        if (machine.session) args.push("--session", machine.session);
        if (machine.temporary) args.push("--temp");
        await ask(args);
        this.folded.delete(name);
        localStorage.setItem("machines.folded", JSON.stringify([...this.folded]));
        delete this.reconnecting[name];
      } catch (e) {
        state.error = String(e.message ?? e);
        state.busy = false;
      }
      localStorage.setItem("machines.reconnecting", JSON.stringify(this.reconnecting));
      this.refreshMachines(cx);
      cx.notify();
    });
  }

  // One look at a time, each place once however often it was asked for meanwhile.
  refreshGit(keys, cx) {
    for (const k of keys) this.pending.add(k);
    if (this.refreshing) return;
    this.refreshing = true;
    cx.spawn(async (cx) => {
      while (this.pending.size) {
        const keys = [...this.pending];
        this.pending.clear();
        await Promise.all(keys.map((key) => this.check(key, cx)));
      }
      const used = new Set(Object.values(this.git).filter(Boolean).map((g) => JSON.parse(g.repo)).filter(([on]) => !on).map(([, repo]) => repo));
      for (const repo of this.watching) if (!used.has(repo)) this.watching.delete(repo);
      this.refreshing = false;
      cx.notify();
    });
  }

  // One place's git: branch, ahead/behind, its repo.
  async check(key, cx) {
    const [on, cwd] = JSON.parse(key);
    this.checked[key] = Date.now();
    this.unsure.delete(key);
    try {
      // A jj repo (colocated or not) answers first: git there only sees a detached HEAD.
      const jjInfo = await this.checkJj(on, cwd);
      if (jjInfo) {
        this.git[key] = jjInfo;
        if (!on) this.watch(JSON.parse(jjInfo.repo)[1], cx);
        return;
      }
      // Ref-only reads avoid scanning the worktree or waking its index watch.
      // Two reads: a folder name may itself contain a newline.
      const [r, common] = await Promise.all([
        exec("git", ["rev-parse", "--path-format=absolute", "--show-toplevel"], { cwd, on }),
        exec("git", ["rev-parse", "--path-format=absolute", "--git-common-dir"], { cwd, on }),
      ]);
      if (r.code !== 0 || common.code !== 0) {
        // Only git's own "no" is remembered as no repo; anything else is asked again.
        if (!/not a git repository/i.test(r.code !== 0 ? r.stderr : common.stderr)) this.unsure.add(key);
        this.git[key] = null;
        return;
      }
      // The repo's own .git folder names it; a worktree's top differs from it.
      const top = r.stdout.replace(/\n$/, ""), repo = common.stdout.replace(/\n$/, "");
      const [branch, counts] = await Promise.all([
        exec("git", ["symbolic-ref", "-q", "HEAD"], { cwd, on }),
        exec("git", ["rev-list", "--left-right", "--count", "HEAD...@{upstream}"], { cwd, on }),
      ]);
      const name = repo.endsWith("/.git") ? base(repo.slice(0, -5)) : base(repo).replace(/\.git$/, "");
      const [ahead, behind] = counts.code === 0 ? counts.stdout.trim().split(/\s+/).map(Number) : [0, 0];
      const info = { name, branch: branch.code === 0 ? branch.stdout.trim().replace(/^refs\/heads\//, "") : "(detached)", ahead, behind, repo: JSON.stringify([on, repo]), linked: repo !== `${top}/.git` };
      this.git[key] = info;
      if (!on) this.watch(repo, cx);
    } catch {
      // Couldn't ask (the machine is away): keep what it showed, look again later.
      this.git[key] ??= null;
      this.unsure.add(key);
    }
  }

  // One place's jj: the nearest local bookmark at or below @ and the non-empty changes
  // since it (as `branch` / `ahead`), else @'s change id. Null: not jj (or no jj there).
  // --ignore-working-copy: no snapshot, so nothing is written and the watch stays quiet.
  async checkJj(on, cwd) {
    const jj = (args) => exec("jj", ["--ignore-working-copy", "--no-pager", "--color=never", ...args], { cwd, on }).catch(() => null);
    const root = await jj(["root"]);
    if (!root || root.code !== 0) return null;
    const top = root.stdout.trim();
    // A secondary workspace's .jj/repo is a file naming the main one's, relative to its .jj/.
    const pointer = await readTextFile(`${top}/.jj/repo`, { on }).catch(() => null);
    const resolve = (p) => {
      const out = [];
      for (const part of (p.startsWith("/") ? p : `${top}/.jj/${p}`).split("/")) {
        if (part === "..") out.pop(); else if (part && part !== ".") out.push(part);
      }
      return "/" + out.join("/");
    };
    const repo = pointer?.trim() ? resolve(pointer.trim()) : `${top}/.jj/repo`;
    const name = base(repo.replace(/\/\.jj\/repo$/, ""));
    const info = { name, branch: null, ahead: 0, behind: 0, repo: JSON.stringify([on, repo]), linked: Boolean(pointer?.trim()), jj: true };
    const T = 'change_id.shortest(8) ++ "\\t" ++ local_bookmarks.map(|b| b.name()).join(" ") ++ "\\n"';
    const near = await jj(["log", "-r", "heads(::@ & bookmarks())", "--no-graph", "-T", T]);
    const bookmark = near?.code === 0 ? near.stdout.split("\n")[0]?.split("\t")[1]?.split(" ")[0] : null;
    if (bookmark) {
      info.branch = bookmark;
      const since = await jj(["log", "-r", "heads(::@ & bookmarks())..@ ~ empty()", "--no-graph", "-T", '"x"']);
      info.ahead = since?.code === 0 ? since.stdout.trim().length : 0;
    } else {
      const at = await jj(["log", "-r", "@", "--no-graph", "-T", T]);
      const id = at?.code === 0 ? at.stdout.split("\t")[0].trim() : "";
      info.branch = id ? `@${id}` : null;
    }
    return info;
  }

  watch(repo, cx) {
    if (this.watching.has(repo)) return;
    this.watching.add(repo);
    cx.spawn(async (cx) => {
      try {
        while (this.watching.has(repo)) {
          await watchFolder(repo);
          const mine = JSON.stringify([null, repo]);
          if (this.watching.has(repo)) this.refreshGit(Object.keys(this.git).filter((k) => this.git[k]?.repo === mine), cx);
        }
      } catch { this.watching.delete(repo); }
    });
  }

  menu(w, moveToFolder) {
    // A popup is as tall as its items; height is only the most.
    openOverlay({ mod: "jj-menu", kind: "popup", width: 200, height: 260, props: { tab: "space", target: { id: w.id, moveToFolder } } });
  }

  agentRows(space, t, collapsed, indent = 0) {
    if (collapsed) return [];
    const allAgents = this.agentSnapshot;
    const allTerminals = this.terminalSnapshot;
    const byAddress = new Map(allAgents.map(agent => [agent.address, agent]));
    const terminalByAddress = new Map(allTerminals.map(terminal => [terminal.address, terminal]));
    const inSpace = allAgents.filter(agent => agent.space === space.id
      && machineKey(agent.address.includes("/") ? agent.address.split("/")[0] : null) === machineKey(space.machine));
    const roots = inSpace.filter(agent => !terminalByAddress.get(agent.address)?.parent);
    const out = [];
    const seen = new Set();
    const visit = (agent, depth = 0) => {
      if (seen.has(agent.address) || depth > 5) return;
      seen.add(agent.address);
      const runtime = agentRuntime(agent);
      out.push(h_flex().id(`nav-agent-${agent.address}`).min_h(34).flex_none().ml(16 + indent + depth * 12).mr(5).my(1).px(7).py(3).gap(7).items_center()
        .rounded(8).border_1().border_color(agent.focused ? t.accent : "#00000000")
        .when(agent.focused, el => el.bg(t.selected)).text_color(t.foreground)
        .hover(el => el.border_color(agent.focused ? t.accent : t.border).bg(agent.focused ? t.selected : t.hover))
        .on_click(() => agent.pane ? run("pane.focus", { pane: agent.pane }) : run("terminal.peek", { terminal: agent.address }))
        .child(div().size(6).flex_none().rounded(3).bg(t[agent.status] ?? t.dim))
        .child(v_flex().flex_1().min_w(0).gap(1)
          .child(div().truncate().text_size(11.5).font_medium().text_color(t.foreground).tooltip(agentSession(agent)).child(agentSession(agent)))
          .when(Boolean(runtime), el => el.child(div().truncate().text_size(9.5).text_color(t.dim).child(runtime))))
        .child(div().flex_none().rounded(5).px(4).py(1).text_size(8.5).text_color(t[agent.status] ?? t.dim)
          .bg((t[agent.status] ?? t.dim) + "20").child(agent.status)));
      for (const child of allTerminals.filter(terminal => terminal.parent === agent.address)) {
        const delegate = byAddress.get(child.address);
        if (delegate) visit(delegate, depth + 1);
        else {
          const rawTitle = child.title ?? "";
          const name = (child.name ?? "").replace(/^\s*OC \| /, "").trim();
          // The opencode viewer titles its terminal "OC | <session title>" — the
          // task summary — which beats OMO-slim's machine name (o-<session id>).
          // Runtimes without that marker keep the name-first chain.
          const title = /^\s*OC \| /.test(rawTitle) ? rawTitle.replace(/^\s*OC \| /, "").trim() : name;
          const label = title && !/^open.?code$/i.test(title) ? title : child.template || "Delegate";
          out.push(h_flex().id(`nav-delegate-${child.address}`).h(26).flex_none().ml(32 + indent + depth * 12).mr(5).my(1).px(7).gap(6).items_center()
          .rounded(7).bg(t.surface).text_size(10.5).text_color(child.status === "blocked" || child.status === "error" ? t.blocked : t.muted)
          .hover(el => el.bg(t.hover).text_color(t.foreground))
          .on_click(() => run("terminal.peek", { terminal: child.address }))
          .child(div().text_color(t.dim).child("↳"))
          .child(div().flex_1().min_w(0).truncate().tooltip(label).child(label)));
        }
      }
    };
    roots.forEach(agent => visit(agent));
    return out;
  }

  orderingDue(now) {
    return this.ordering && now - this.ordering.at >= 1000
      && this.ordering.machines.every(name => machines().some(m => m.name === name && m.layout === "ready"));
  }

  // Spaces in order, each worktree space moved under its main checkout's.
  ordered() {
    const sp = spaces(), ps = panes();
    const ready = (w) => this.shown.has(w.id) || where(w, ps) in this.git || Date.now() - (this.born[w.id] ??= Date.now()) > 1500;
    for (const w of sp) if (!this.shown.has(w.id) && ready(w)) this.shown.add(w.id);
    const list = sp.map((w, i) => ({ w, i, g: this.git[where(w, ps)] ?? null }));
    const mains = new Set(list.filter((r) => r.g && !r.g.linked).map((r) => r.g.repo));
    const nested = (r) => r.g?.linked && mains.has(r.g.repo);
    const out = [];
    const placed = new Set(); // repos whose worktrees are listed (under the first of its spaces)
    for (const r of list) {
      if (nested(r)) continue;
      out.push({ ...r, tree: null });
      if (!r.g || r.g.linked || placed.has(r.g.repo)) continue;
      placed.add(r.g.repo);
      const kids = list.filter((k) => nested(k) && k.g.repo === r.g.repo);
      kids.forEach((k, n) => out.push({ ...k, tree: n === kids.length - 1 ? "└─" : "├─" }));
    }
    // Simulate the batch so later indexes include earlier moves. An attempted
    // write can lose a sync conflict: allow the echo to settle before retrying.
    const order = sp.map(w => w.id);
    const target = out.map(r => r.w.id);
    const key = JSON.stringify([order, target, machines()]);
    if (order.every((id, i) => id === target[i])) {
      this.ordering = null;
    } else if (this.ordering?.key !== key || this.orderingDue(Date.now())) {
      const moved = new Set();
      this.ordering = { key, at: Date.now(), machines: [] };
      for (let i = 0; i < out.length; i++) {
        const from = order.indexOf(out[i].w.id);
        if (from === i) continue;
        run("space.move", { id: out[i].w.id, index: i + 1 });
        moved.add(out[i].w.machine ?? null);
        order.splice(i, 0, order.splice(from, 1)[0]);
      }
      this.ordering.machines = [...moved];
    }
    return out.filter(r => this.shown.has(r.w.id));
  }

  // The rows, under a header per machine once one isn't this computer.
  grouped(t, collapsed) {
    const rows = this.ordered();
    const draw = (r) => (collapsed ? this.compact(r, t) : this.row(r, t));
    // Machines whose core is known to be unreachable stack at the very bottom;
    // everything else — including machines the list hasn't heard of yet — sits
    // alphabetical above them.
    const stateOf = (name) => (this.machines.find(k => k.name === name) ?? this.reconnecting[name]?.machine)?.state;
    const unreachable = (name) => {
      const state = stateOf(name);
      return state !== undefined && state !== "connected";
    };
    const remote = [...new Set([...rows.map(r => r.w.machine).filter(Boolean), ...Object.keys(shared(SECTIONS) ?? {}).filter(k => k), ...this.machines.map(m => m.name), ...Object.keys(this.reconnecting)])]
      .sort((a, b) => Number(unreachable(a)) - Number(unreachable(b)) || a.localeCompare(b));
    const loading = m => {
      const layout = machines().find(k => k.name === m)?.layout;
      return layout === "loading" || (!layout && this.machines.some(k => k.name === m && k.state === "connected"))
        || spaces().some(s => (s.machine ?? null) === m && !this.shown.has(s.id));
    };
    const loadingRow = m => h_flex().id(`machine-loading-${m ?? "local"}`).h(28).flex_none().px(collapsed ? 0 : 8).items_center().when(collapsed, el => el.justify_center()).text_size(12).text_color(t.dim).child(collapsed ? "…" : "Loading…");
    const machineNames = [null, ...remote];
    const group = (m) => {
      const mine = rows.filter((r) => (r.w.machine ?? null) === m);
      const nav = this.section(m); // folders and assignments owned by this machine
      const repair = this.reconnecting[m];
      const machine = this.machines.find(k => k.name === m) ?? repair?.machine;
      const connected = !m || machine?.state === "connected";
      const rebuilt = this.rebuilt(machine) || !!repair;
      const login = machine?.state === "needs_login" ? `hc machine login ${m}` : null;
      const folded = this.folded.has(m);
      // An offline machine keeps its header only, and a rebuilt one shows the
      // connect row instead of spaces: nothing to drop down, no arrow.
      const offline = Boolean(m) && machine && machine.state !== "connected";
      const foldable = !offline && !rebuilt;
      const icon = svg(`mods/workspace-chrome/${m ? "server" : "monitor"}.svg`).size(13).flex_none();
      const badge = div().absolute().right(-3).bottom(-2).size(6).rounded(3).border_1().border_color(t.chrome).bg(connected ? t.ansi2 : t.dim);
      const head = h_flex().id(`machine-${m ?? "local"}`).h(26).flex_none().px(collapsed ? 0 : 8).gap(7).items_center().text_size(11).text_color(t.dim)
        .when(collapsed, el => el.mt(4).w(RAIL_CELL).justify_center().rounded(6).tooltip(login ? `${m} needs a login: run ${login}. Click for Copy.` : m ? `${m} · ${connected ? "connected" : (machine?.state ?? "asleep").replace(/_/g, " ")}` : "This computer"))
        .cursor_pointer().hover(s => s.bg(t.hover))
        .on_click((_e, cx) => {
          if (collapsed && login) { run("app.settings", { section: "machines" }); return; }
          folded ? this.folded.delete(m) : this.folded.add(m);
          localStorage.setItem("machines.folded", JSON.stringify([...this.folded]));
          cx.notify();
        })
        .when(!collapsed, el => el.child(icon))
        .when(collapsed, el => el.child(div().relative().flex_none().child(icon).when(Boolean(m), el => el.child(badge))))
        .when(!collapsed, el => el.child(div().flex_1().truncate().child(m ?? "This computer"))
          .when(!connected && !rebuilt && !login, el => el.child(div().flex_none().child((machine?.state ?? "asleep").replace(/_/g, " "))))
          .when(rebuilt, el => el.child(h_flex().flex_none().gap(3).items_center()
            .child(div().max_w(140).truncate().child(repair?.error || "rebuilt ·"))
            .child(div().id(`machine-connect-${m}`).text_color(repair?.error ? t.blocked : t.muted)
              .hover(s => s.text_color(t.foreground))
              .tooltip(repair?.error || "This machine was rebuilt or replaced. Click to connect to the new one.")
              .on_click((_e, cx) => { cx.stop_propagation(); this.reconnect(machine, cx); })
              .child(repair?.busy ? "Connecting…" : "Connect"))))
           .when(connected, el => el.child(div().id(`machine-add-${m ?? "local"}`).flex_none().px(4).rounded(4).hover(s => s.bg(t.hover).text_color(t.foreground))
             .on_click((_e, cx) => { cx.stop_propagation(); run("space.new", { machine: m ?? "" }); }).child("+")))
           .when(connected, el => el.child(div().id(`folder-add-${m ?? "local"}`).flex_none().px(4).rounded(4).hover(s => s.bg(t.hover).text_color(t.foreground))
             .tooltip("New folder").on_click((_e, cx) => { cx.stop_propagation(); this.openFolderDialog("create", { machine: m }); }).child("▰+")))
           .child(div().size(6).rounded(3).flex_none().bg(connected ? t.ansi2 : t.dim))
           .when(foldable, el => el.child(svg(`mods/workspace-chrome/chevron-${folded ? "right" : "down"}.svg`).size(11).flex_none())));
      const empty = h_flex().id(`machine-new-${m ?? "local"}`).h(28).flex_none().px(collapsed ? 0 : 8).gap(7).items_center().rounded(7)
        .text_size(12).text_color(t.dim).hover(s => s.bg(t.hover).text_color(t.foreground))
        .on_click(() => run("space.new", { machine: m ?? "" }))
        .when(collapsed, el => el.w(RAIL_CELL).rounded(6).justify_center().tooltip(`New space on ${m ?? "this computer"}`)
          .child(h_flex().size(18).rounded(5).border_1().border_color(t.dim).items_center().justify_center()
            .child(svg("mods/workspace-chrome/plus.svg").size(10))))
        .when(!collapsed, el => el.child(svg("mods/workspace-chrome/plus.svg").size(12)).child("New space there"));
      if (!collapsed && rebuilt) return [head];
      const cell = collapsed ? railCell : (el) => el;
      const guidance = !collapsed && login ? [v_flex().px(8).pb(6).gap(3).flex_none()
        .child(div().text_size(11).text_color(t.blocked).child("needs a login: run"))
        .child(h_flex().gap(5).items_center()
          .child(div().flex_1().min_w(0).truncate().tooltip(login).text_size(11).text_color(t.muted).child(login))
          .child(div().id(`machine-login-copy-${m}`).flex_none().px(5).py(2).rounded(4)
            .text_size(11).text_color(t.foreground).bg(t.raised).cursor_pointer().hover(s => s.bg(t.hover))
            .on_click((_e, cx) => { cx.stop_propagation(); cx.write_to_clipboard(login); this.copiedLogin = login; cx.notify(); })
            .child(this.copiedLogin === login ? "Copied" : "Copy")))] : [];
      // A machine whose core can't answer keeps its header — and any fix-it
      // guidance — but drops its contents: its spaces and agents would only
      // be stale last-known states.
      if (offline) return [cell(head), ...guidance];
      // Ids arrive qualified or owner-plain depending on who wrote the entry
      // (see sync.js); resolveAssignment covers both forms.
      const assigned = (space) => resolveAssignment(nav.assignments, space);
      const folderRows = () => {
        const folders = nav.folders;
        const ownerByRepo = new Map(mine.filter(row => !row.tree && row.g).map(row => [row.g.repo, row]));
        const folderOf = (row) => assigned(folderOwner(row, ownerByRepo).w);
        const sections = folders.map(folder => ({ folder, id: folder.id, name: folder.name }));
        if (mine.some(row => !folderOf(row))) sections.push({ folder: null, id: UNFILED, name: "Unfiled" });
        return sections.flatMap(({ folder, id, name }) => {
          const members = mine.filter(row => folder ? folderOf(row) === folder.id : !folderOf(row));
          const roots = members.filter(row => !row.tree);
          const key = `${m ?? "local"}/${id}`;
          const isFolded = this.foldedFolders.has(key);
          // A folder drag only ever arranges its own machine's list.
          const drag = this.pressedFolder && machineKey(this.pressedFolder.machine) === machineKey(m) ? this.pressedFolder : null;
          const fromIndex = drag ? folders.findIndex((f) => f.id === drag.id) : -1;
          const toIndex = folders.findIndex((f) => f.id === id);
          const header = h_flex().id(`folder-${key}`).h(27).flex_none().ml(6).mr(3).px(7).gap(6).items_center().rounded(7).relative()
            .text_size(11).font_medium().text_color(t.muted).hover(el => el.bg(this.hoveredFolder === key ? t.selected : t.hover).text_color(t.foreground))
            .on_hover((on, cx) => { this.hoveredFolder = on ? key : null; cx.notify(); })
            .when(folder && drag && drag.id === folder.id && this.overFolder !== folder.id, (el) => el.opacity(0.5))
            .when(folder && drag && drag.id !== folder.id && this.overFolder === folder.id, (el) => el.child(
              div().absolute().left(0).right(0).h(2).bg(t.accent)
                .when(fromIndex < toIndex, (line) => line.bottom(0))
                .when(fromIndex > toIndex, (line) => line.top(0)),
            ))
            .on_mouse_down("left", (_e, cx) => {
              if (!folder) return; // Unfiled is not reorderable
              this.pressedFolder = { machine: m, id: folder.id };
              this.overFolder = null;
              cx.notify();
            })
            .on_mouse_move((_e, cx) => {
              if (!this.pressedFolder || !folder) return;
              const over = this.pressedFolder.id !== folder.id && machineKey(this.pressedFolder.machine) === machineKey(m) ? folder.id : null;
              if (this.overFolder !== over) { this.overFolder = over; cx.notify(); }
            })
          .on_mouse_up("left", (_e, cx) => {
              if (this.pressed !== null) {
                const source = spaces().find(space => space.id === this.pressed);
                if (source && machineKey(source.machine) === machineKey(m)) this.moveSpace(source.id, id);
                this.pressed = null; this.over = null; this.hoveredSpace = null; cx.notify(); return;
              }
              const dragged = this.pressedFolder;
              const target = this.overFolder;
              this.pressedFolder = null;
              this.overFolder = null;
              if (dragged && folder && target === folder.id && dragged.id !== folder.id
                  && machineKey(dragged.machine) === machineKey(m)) {
                const state = this.section(m);
                const list = state.folders;
                const from = list.findIndex((f) => f.id === dragged.id);
                const to = list.findIndex((f) => f.id === folder.id);
                if (from !== -1 && to !== -1 && from !== to) {
                  list.splice(to, 0, list.splice(from, 1)[0]);
                  this.saveSection(m, state);
                }
              } else {
                isFolded ? this.foldedFolders.delete(key) : this.foldedFolders.add(key);
                localStorage.setItem(FOLDED_FOLDERS, JSON.stringify([...this.foldedFolders]));
              }
              cx.notify();
            })
            .on_mouse_down("right", (_e, cx) => {
              if (folder) { cx.stop_propagation(); this.openFolderDialog("actions", { machine: m, folderId: folder.id }); }
            })
            .when(members.length > 0, el => el.child(svg(`mods/workspace-chrome/chevron-${isFolded ? "right" : "down"}.svg`).size(11).flex_none()))
            .child(svg("mods/workspace-chrome/folder.svg").size(13).flex_none().text_color(t.muted))
            .child(div().flex_1().truncate().child(name))
            .child(div().flex_none().text_color(t.dim).child(String(members.length)))
            .when(folder && this.hoveredFolder === key, el => el.child(div().id(`folder-actions-${folder.id}`).px(3).text_color(t.muted)
              .on_click((_e, cx) => { cx.stop_propagation(); this.openFolderDialog("actions", { machine: m, folderId: folder.id }); }).child("···")));
          const workspaceCard = (root) => {
            const worktrees = root.g ? members.filter(row => row.tree && row.g?.repo === root.g.repo) : [];
            const selected = root.w.active || worktrees.some(worktree => worktree.w.active);
            const children = [draw(root), ...this.agentRows(root.w, t, collapsed)];
            for (const worktree of worktrees) {
              children.push(
                div().id(`worktree-divider-${worktree.w.id}`).ml(13).mr(7).my(2).h(1).flex_none().bg(t.border),
                draw(worktree),
                ...this.agentRows(worktree.w, t, collapsed),
              );
            }
            return v_flex().id(`workspace-card-${root.w.id}`).ml(17).mr(3).mb(6).p(4).gap(2)
              .border_1().border_color(selected ? t.accent : "#00000000").rounded(10)
              .when(selected, el => el.bg(t.surface))
              .hover(el => el.bg(t.surface).border_color(selected ? t.accent : t.border))
              .children(children);
          };
          return [header, ...(isFolded ? [] : roots.map(workspaceCard))];
        });
      };
      return [cell(head), ...guidance, ...(folded ? [] : collapsed
        ? (mine.length ? mine.map(draw) : [loading(m) ? loadingRow(m) : cell(empty)])
        : (mine.length || nav.folders.length
          ? folderRows()
          : [loading(m) ? loadingRow(m) : cell(empty)]))];
    };
    // Machines whose core can't answer stack at the very bottom of the nav —
    // right above the sidebar footer — with the gap between them and the rest
    // of the list closing as the list grows.
    const offlineNames = machineNames.filter(name => unreachable(name));
    return [
      ...machineNames.filter(name => !unreachable(name)).flatMap(group),
      ...(offlineNames.length ? [v_flex().flex_1()] : []),
      ...offlineNames.flatMap(group),
    ];
  }

  // Only what's unusual, after the name: "herdr \u00b7 spike \u21912 \u21931". The repo or
  // branch goes when the name already says it (a worktree is named after its branch),
  // and master/main go: nearly every space is on one.
  gitTail(g, tree, name, t) {
    const raw = g.branch ?? "detached";
    const same = (a) => a.toLowerCase() === name.toLowerCase();
    const branch = same(raw) || raw === "master" || raw === "main" ? "" : raw;
    const repo = tree || same(g.name) ? "" : g.name;
    const where = [repo, branch].filter(Boolean).join(" \u00b7 ");
    return h_flex()
      .flex_1()
      .min_w(0)
      .gap(5)
      .justify_end()
      .items_center()
      .text_size(11.5)
      .text_color(t.dim)
      .when(Boolean(where), (el) => el.child(div().min_w(0).truncate().child(where)))
      .when(g.ahead > 0, (el) => el.child(div().flex_none().text_color(t.ansi2).child(`\u2191${g.ahead}`)))
      .when(g.behind > 0, (el) => el.child(div().flex_none().text_color(t.ansi1).child(`\u2193${g.behind}`)));
  }

  row({ w, i, g, tree }, t) {
    const on = w.active;
    const fromIndex = this.pressed === null ? -1 : spaces().findIndex(s => s.id === this.pressed);
    const colors = shared("space.colors") ?? {};
    const color = colors[w.id] ?? "ansi6";
    const fill = color.startsWith("#") ? color : (MARK[color] ?? t[color]);
    return v_flex()
      .relative()
      .id(`space-${w.id}`)
      .px(8)
      .h(rowHeight({ tree }))
      .flex_none()
      .justify_center()
      .rounded(8)
      .when(on, (el) => el.bg(t.selected))
      .when(!on, (el) => el.hover((s) => s.bg(t.hover)))
      .when(this.pressed === w.id && this.over !== w.id, (el) => el.opacity(0.5))
      .when(this.pressed !== null && this.over === w.id && this.pressed !== w.id, (el) => el.child(
        div().absolute().left(0).right(0).h(2).bg(t.accent)
          .when(fromIndex < i, line => line.bottom(0))
          .when(fromIndex > i, line => line.top(0)),
      ))
      .on_mouse_down("left", () => {
        this.pressed = tree ? null : w.id;
        this.over = tree ? null : w.id;
        this.hoveredSpace = w.id;
      })
      .on_mouse_move((_e, cx) => {
        const source = spaces().find(s => s.id === this.pressed);
        const over = source && !tree && (source.machine ?? null) === (w.machine ?? null) ? w.id : null;
        if (this.pressed !== null && this.over !== over) {
          this.over = over;
          cx.notify();
        }
      })
      .on_mouse_up("left", (_e, cx) => {
        const from = this.pressed;
        const over = this.over;
        const folderKey = this.hoveredFolder;
        this.pressed = null;
        this.over = null;
        this.hoveredSpace = null;
        if (from !== null && !tree && over === w.id && from !== w.id) {
          const index = spaces().findIndex(s => s.id === w.id);
          if (index !== -1) run("space.move", { id: from, index: index + 1 });
        } else if (from === w.id && folderKey) {
          const folderId = folderKey.slice(folderKey.indexOf("/") + 1);
          this.moveSpace(w.id, folderId);
        } else if (from === w.id || (tree && from === null)) run("space.select", { id: w.id });
        cx.notify();
      })
      .on_mouse_down("right", () => this.menu(w, !tree))
      .on_hover((on, cx) => { if (!on && this.hoveredSpace === w.id) this.hoveredSpace = null; else if (on) this.hoveredSpace = w.id; cx.notify(); })
      .child(
        h_flex()
          .gap(9)
          .items_center()
          .when(Boolean(tree), el => el.child(h_flex().size(18).flex_none().items_center().justify_center()
            .child(svg("mods/workspace-chrome/branch.svg").size(12).text_color(t.dim))))
          .when(!tree, el => el.child(h_flex().size(18).flex_none().rounded(5).bg(fill).items_center().justify_center().text_size(10.5).font_bold().text_color("#ffffff").child([...w.name][0]?.toUpperCase() ?? "?")))
            .child(div().flex_shrink(0).max_w(150).truncate().text_size(tree ? 10.5 : 12).font_medium().text_color(t.foreground).child(w.name))
            .child(g ? this.gitTail(g, tree, w.name, t) : div().flex_1()),
       );
  }

  compact({ w, i }, t) {
    return railCell(h_flex()
      .id(`space-${w.id}`)
      .relative()
      .w(RAIL_CELL)
      .h(26)
      .rounded(6)
      .justify_center()
      .items_center()
      .when(w.active, (el) => el.bg(t.selected))
      .when(!w.active, (el) => el.hover((s) => s.bg(t.hover)))
      .on_click(() => run("space.select", { id: w.id }))
      .child(div().text_color(w.active ? t.foreground : t.muted).child(String(i + 1)))
      .child(div().absolute().right(5).text_color(tone(t, w.status)).child(glyph(w.status))));
  }

  render() {
    const t = theme();
    if (props()?.folderDialog) return this.folderDialog(t);
    this.agentSnapshot = agents();
    this.terminalSnapshot = terminals().filter(terminal => terminal.state === "live");
    const collapsed = narrow();
    const palette = ["ansi6", "ansi3", "ansi4", "ansi5", "ansi2", "ansi1"];
    const sp = spaces();
    const ids = new Set(sp.map(p => p.id));
    const kept = Object.fromEntries(Object.entries(shared("space.colors") ?? {}).filter(([id]) => ids.has(id)));
    let changed = Object.keys(kept).length !== Object.keys(shared("space.colors") ?? {}).length;
    for (const p of sp) {
      if (kept[p.id] || p.name === "~") continue;
      const uses = c => Object.values(kept).filter(v => v === c).length;
      kept[p.id] = palette.reduce((best, c) => uses(c) < uses(best) ? c : best);
      changed = true;
    }
    if (changed) setShared("space.colors", kept);
    return v_flex().size_full().min_h(0).bg(t.chrome).text_size(13)
      .child(h_flex().h(31).pl(16).pr(10).items_center().justify_between().text_size(11.5).text_color(t.dim)
        .when(collapsed, el => el.pl(0).pr(0).justify_center())
        .when(!collapsed, el => el.child("Workspaces"))
        .child(div().id("space-new").size(26).flex_none().flex().items_center().justify_center().rounded(6).hover(s => s.bg(t.hover).text_color(t.foreground))
          .on_click(() => run("space.new")).child(svg("mods/workspace-chrome/plus.svg").size(14))))
      .child(v_flex().flex_1().min_h(0).px(collapsed ? 0 : 8).pb(14).overflow_y_scrollbar().mode("always")
        .on_mouse_up("left", (_e, cx) => { this.pressed = null; this.pressedFolder = null; this.overFolder = null; cx.notify(); })
        .children(this.grouped(t, collapsed)));
  }
}
