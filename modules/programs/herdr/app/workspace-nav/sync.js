// Cross-machine replication of workspace-nav sections over the herdr machine
// channel. Each machine owns one canonical file (home-relative FILE) holding
// its own section; every window keeps a cache of every machine's section in
// the shared blob, pulls each owner's file on a tick, and pushes edits made
// to a remote section back to its owner. Last write wins: a file carries the
// time of its last write, a newer file replaces an older cache, and a cache
// newer than its own file is written back. A machine that sets HERDR_APP_HOME
// keeps its file outside FILE and simply does not sync.

// Home-relative on purpose: peers read it with the owner's home as cwd, so a
// different home path on another machine still resolves.
export const FILE = ".config/herdr-app/workspace-nav-sections.json";

// Space ids are machine-qualified when a window renders another machine's
// spaces ("unsouled/sp…"), while the owner's own app writes plain ids. Look
// both up; the owner's file only ever holds the plain form.
export function assignmentKeys(space) {
  const keys = [space.id];
  const machine = space.machine;
  if (machine && space.id.startsWith(`${machine}/`)) keys.push(space.id.slice(machine.length + 1));
  return keys;
}

export function resolveAssignment(assignments, space) {
  for (const key of assignmentKeys(space)) if (assignments[key] !== undefined) return assignments[key];
  return undefined;
}

// Flatten a section's assignments into the owner's native (plain-id) form
// before pushing. A viewer's machine-qualified edit wins over a plain key the
// cache carried from the owner's file, so the two passes go in that order.
export function normalizeAssignments(machine, assignments) {
  const out = {};
  for (const [key, id] of Object.entries(assignments)) {
    if (!key.startsWith(`${machine}/`)) out[key] = id;
  }
  for (const [key, id] of Object.entries(assignments)) {
    if (key.startsWith(`${machine}/`)) out[key.slice(machine.length + 1)] = id;
  }
  return out;
}

export function sameSection(a, b) {
  return JSON.stringify(a) === JSON.stringify(b);
}