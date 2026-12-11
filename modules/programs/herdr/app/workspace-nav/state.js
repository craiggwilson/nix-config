// Each machine owns its grouping: its folders and space assignments live in a
// small JSON file on that machine (~/.local/state/herdr/workspace-nav.json), so
// every window that can reach it shows the same arrangement.

// A folder name is user input that must reach the machine's shell as data,
// never as code.
export function shQuote(text) {
  return `'${String(text).replace(/'/g, `'\\''`)}'`;
}

// The file never names its machine; the reader qualifies folders with the
// machine it read the file from (null for the computer the window runs on).
export function toFileState(section) {
  return {
    folders: section.folders.map(({ id, name }) => ({ id, name })),
    assignments: section.assignments,
  };
}

export function fromFileState(data, machine) {
  return data && Array.isArray(data.folders) && data.assignments && !Array.isArray(data.assignments)
    && typeof data.assignments === "object"
    ? { folders: data.folders.map((folder) => ({ ...folder, machine })), assignments: data.assignments }
    : null;
}
