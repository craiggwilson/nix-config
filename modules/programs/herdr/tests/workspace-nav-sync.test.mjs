import assert from "node:assert/strict";
import test from "node:test";
import { assignmentKeys, resolveAssignment, normalizeAssignments, sameSection } from "../app/workspace-nav/sync.js";

// Real ids from herdr-app ls: unsouled's spaces render machine-qualified from
// blackflame and plain on unsouled itself.
const QUALIFIED = "unsouled/sp90d5da6b57dfa97cf971b74393e1be8d";
const PLAIN = "sp90d5da6b57dfa97cf971b74393e1be8d";
const remote = { id: QUALIFIED, machine: "unsouled" };
const local = { id: "sp854a64f89b0fbf4ed01f7cea1818a2ca", machine: null };

test("assignment keys cover both the qualified and the owner-plain form", () => {
  assert.deepEqual(assignmentKeys(remote), [QUALIFIED, PLAIN]);
  assert.deepEqual(assignmentKeys(local), ["sp854a64f89b0fbf4ed01f7cea1818a2ca"]);
  // A remote space whose id does not carry its machine's prefix: only the id.
  assert.deepEqual(assignmentKeys({ id: "sp123", machine: "unsouled" }), ["sp123"]);
});

test("resolveAssignment finds the owner-plain key a peer's file carries", () => {
  assert.equal(resolveAssignment({ [PLAIN]: "folder-work" }, remote), "folder-work");
  assert.equal(resolveAssignment({ [QUALIFIED]: "folder-work" }, remote), "folder-work");
  assert.equal(resolveAssignment({ other: "folder-work" }, remote), undefined);
});

test("normalizeAssignments flattens to the owner's native form", () => {
  const assignments = {
    spUntouched: "folder-a", // plain key carried from the owner's file
    [QUALIFIED]: "folder-b", // this window's edit, machine-qualified
  };

  assert.deepEqual(normalizeAssignments("unsouled", assignments), {
    spUntouched: "folder-a",
    [PLAIN]: "folder-b",
  });
});

test("a qualified edit wins over the plain key it collides with", () => {
  const assignments = { [PLAIN]: "folder-old", [QUALIFIED]: "folder-new" };

  assert.deepEqual(normalizeAssignments("unsouled", assignments), { [PLAIN]: "folder-new" });
});

test("sameSection compares by content", () => {
  const a = { folders: [{ id: "f1", name: "Work" }], assignments: { x: "f1" } };
  const b = { folders: [{ id: "f1", name: "Work" }], assignments: { x: "f1" } };

  assert.ok(sameSection(a, b));
  assert.ok(!sameSection(a, { ...a, assignments: {} }));
});

test("a remote move round-trips through the owner's file", () => {
  // blackflame moves florence-docs into Work; the cache holds the qualified
  // key, the owner's file must end up with the plain one.
  const cache = { folders: [{ id: "folder-work", name: "Work", machine: "unsouled" }], assignments: { [QUALIFIED]: "folder-work" } };
  const ownerFile = {
    folders: cache.folders,
    assignments: normalizeAssignments("unsouled", cache.assignments),
  };

  assert.deepEqual(ownerFile.assignments, { [PLAIN]: "folder-work" });
  // unsouled's own window resolves it for the same space.
  assert.equal(resolveAssignment(ownerFile.assignments, { id: PLAIN, machine: null }), "folder-work");
  // …and blackflame still resolves its qualified view of the owner's file.
  assert.equal(resolveAssignment(ownerFile.assignments, remote), "folder-work");
});