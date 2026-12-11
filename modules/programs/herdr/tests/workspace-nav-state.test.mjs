import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import test from "node:test";
import { fromFileState, shQuote, toFileState } from "../app/workspace-nav/state.js";

test("shQuote survives a shell round trip with metacharacters", () => {
  const evil = "Craig's folder $(rm -rf ~) `x` \"y\" $HOME \n z";
  const out = execFileSync("/bin/sh", ["-c", `printf %s ${shQuote(evil)}`]).toString();

  assert.equal(out, evil);
});

test("file state drops the machine name and the reader restores it", () => {
  const section = { folders: [{ id: "f1", machine: "blackflame", name: "Atlas" }], assignments: { "/srv/api": "f1" } };

  assert.deepEqual(toFileState(section), { folders: [{ id: "f1", name: "Atlas" }], assignments: { "/srv/api": "f1" } });
  assert.deepEqual(fromFileState(toFileState(section), "blackflame"), section);
});

test("junk file content reads as no section", () => {
  assert.equal(fromFileState(null, null), null);
  assert.equal(fromFileState({}, null), null);
  assert.equal(fromFileState({ folders: "x", assignments: {} }, null), null);
  assert.equal(fromFileState({ folders: [], assignments: [] }, null), null);
});
