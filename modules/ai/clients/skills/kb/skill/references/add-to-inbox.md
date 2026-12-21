# Add to Inbox

Capture a thought, note, or fragment into the KB inbox. Pure capture — no synthesis, no note creation.

## Workflow

1. Use the content the user provided. If they asked to capture something without providing content, ask what to capture.
2. Append it to `~/Projects/github.com/craiggwilson/kb/inbox/inbox.md`:
   - A single-line thought → append as a bullet under the existing content:

     ```markdown
     - <captured content>
     ```

   - Multi-line content or a paste → append as a blockquote or paragraph instead of a bullet.
3. Confirm what was added. Do not process it — inbox processing is a separate workflow (`references/process-inbox.md`).
