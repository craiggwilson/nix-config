---
name: plan-show
description: Use whenever the user wants to see or review an idea, proposal, plan, design, or OpenSpec change visually. Turn the source into a polished, self-contained HTML presentation and open it in a Herdr browser pane beside the coding agent; do not settle for a long Markdown dump or Mermaid-only rendering.
---

# Present an idea or plan

Give the user a readable visual artifact beside the agent, while keeping the source plan or OpenSpec files canonical. Use this for proposals, architecture, phased plans, and substantial idea exploration; short conversational sketches can stay in chat.

## Steps

1. Read the source material before presenting it. For OpenSpec, use the relevant `proposal.md` and `design.md`; for other work, use the agreed plan or notes. Keep the source unchanged.
2. Write one self-contained page at `/tmp/opencode/plans/<short-name>.html` (create the folder). Shape it for the material instead of forcing a generic template: make the goal and recommendation easy to scan, use visual sections for options, flow, sequence, phases, risks, and open questions where useful, and keep prose concise.
3. Use semantic HTML, responsive inline CSS, and inline SVG for diagrams when helpful. Make it legible in both light and dark browser themes and accessible by keyboard. Keep it offline and private: no external scripts, fonts, images, trackers, embedded remote pages, or remote assets. Escape source text rather than injecting it as markup; use no page scripts unless the page genuinely needs interaction.
4. Open it beside the invoking agent with `plan-show /tmp/opencode/plans/<short-name>.html`. This command opens the HTML in the Herdr browser; do not use the system browser or the retired Markdown pane. If the command fails, report that rather than silently opening an external browser.
5. In chat, give a brief summary and ask for feedback. The page is a disposable presentation, not a replacement for the source artifacts. Reopen or reload the same local file after edits.

## Review feedback

- The browser can send selected page text to the agent (`Ctrl+S`) or let the user pick an element (`Ctrl+K`). Tell the user they can add their question or comment in the agent conversation after sending the selection.
- Do not imply those sends create persistent, page-anchored annotations or a multi-comment review queue; the browser does not provide that workflow today.

## Limits

- `herdr-web-browser` and a running Herdr app are required. The browser uses its own Nix-managed Chromium binary and Herdr-owned state profile; never run `import-logins` or import user cookies for plan review.
- Keep generated pages in `/tmp/opencode/plans/` unless the user asks to save or share them elsewhere.
