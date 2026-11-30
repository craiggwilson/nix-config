import { Plugin } from "@opencode/plugin/tui";
import { setupMetadata } from "./agent-metadata-plugin.js";

export default Plugin.define({
  id: "herdr-agent-metadata.tui",
  setup: setupMetadata,
});
