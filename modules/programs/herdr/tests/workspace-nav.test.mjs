import assert from "node:assert/strict";
import test from "node:test";
import { folderOwner } from "../app/workspace-nav/ownership.js";

test("a linked worktree inherits its workspace folder owner", () => {
  const workspace = { w: { id: "aictl" }, g: { repo: "repo-aictl" }, tree: null };
  const worktree = { w: { id: "temp" }, g: { repo: "repo-aictl" }, tree: "└─" };
  const rootsByRepo = new Map([[workspace.g.repo, workspace]]);

  assert.equal(folderOwner(worktree, rootsByRepo), workspace);
});

test("unlinked spaces remain their own folder owner", () => {
  const space = { w: { id: "other" }, g: null, tree: null };

  assert.equal(folderOwner(space, new Map()), space);
});
