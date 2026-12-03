---
name: plan-show
description: Use whenever the user wants to see or review an idea, proposal, plan, design, or OpenSpec change visually. Turn the source into a polished, self-contained HTML presentation and open it in a Herdr browser pane beside the coding agent; do not settle for a long Markdown dump or Mermaid-only rendering.
---

# Present an idea or plan

Give the user a readable visual artifact beside the agent, while keeping the source plan or OpenSpec files canonical. Use this for proposals, architecture, phased plans, and substantial idea exploration; short conversational sketches can stay in chat.

## Steps

1. Read the source material before presenting it. For OpenSpec, use the relevant `proposal.md` and `design.md`; for other work, use the agreed plan or notes. Keep the source unchanged.
2. Write one self-contained page at `/tmp/opencode/plans/<short-name>.html` (create the folder). Shape it for the material instead of forcing a generic template: make the goal and recommendation easy to scan, use visual sections for options, flow, sequence, phases, risks, and open questions where useful, and keep prose concise.
3. Use semantic HTML, responsive inline CSS, and inline SVG for diagrams when helpful. Give it a light and a dark theme with a toggle, following the system theme by default (see "Visual design"), and make it accessible by keyboard. Keep it offline and private: no external scripts, fonts, images, trackers, embedded remote pages, or remote assets. Escape source text rather than injecting it as markup; use no page scripts beyond the theme toggle unless the page genuinely needs interaction.
4. Design it to look like a well-made product page, not a default document. Follow "Visual design" below.
5. Open it beside the invoking agent with `plan-show /tmp/opencode/plans/<short-name>.html`. This command opens the HTML in the Herdr browser; do not use the system browser or the retired Markdown pane. If the command fails, report that rather than silently opening an external browser.
6. In chat, give a brief summary and ask for feedback. The page is a disposable presentation, not a replacement for the source artifacts. Reopen or reload the same local file after edits.

## Visual design

Use only fonts that come with common systems; install or embed nothing. Use the stacks below. They name the platform UI fonts, then Helvetica and Arial, which Linux maps to Liberation Sans or a similar font. Never start with `system-ui`: on some Linux setups it resolves to a monospaced coding font.

- Text: `-apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Helvetica Neue", Helvetica, Arial, sans-serif`. Use `font-variant-numeric: tabular-nums` in tables.
- Headings: the same stack at weight 650–750, with `letter-spacing: -0.02em`.
- Code, IDs and paths: `ui-monospace, "SF Mono", Menlo, Consolas, "Liberation Mono", "DejaVu Sans Mono", monospace`, at 0.88em.

Type and space:

- Body text 16–17px with line-height 1.6, and lines of at most about 70 characters (`max-width: 68ch` for prose). Use a clear scale, such as 14 / 16 / 20 / 28 / 40px.
- Space on a 4px or 8px grid, and be generous: about 56–72px between sections. White space separates things better than lines and boxes.

Colour:

- Support both themes, following the system by default. Set `color-scheme: light dark` on `:root` and define every colour once, as a custom property using `light-dark(<light>, <dark>)`. Add `:root[data-theme=light]{color-scheme:light}` and `:root[data-theme=dark]{color-scheme:dark}` to force a theme.
- Add a small fixed pill button in the top-right corner that switches themes. Its script, inline and only a few lines long: read a saved choice from `localStorage` and apply it as `data-theme`; otherwise follow `matchMedia("(prefers-color-scheme: dark)")`. On click, set the opposite theme and save it. The label names the theme it switches to, and it updates when the system theme changes. It is a real `<button>` with an `aria-label` and a visible focus ring.
- Use near-neutral, slightly tinted backgrounds, never pure white or pure black. For example: light `#fbfbfa`, surface `#ffffff`, border `#e4e4e0`, text `#1c1f24`; dark `#0e1116`, surface `#151a21`, border `#262d37`, text `#e4e7ec`. Give each hue a darker shade for light and a lighter shade for dark, each with a tinted background to match.
- Pick one accent hue plus at most three semantic hues: success, warning and danger. Keep them muted, roughly as saturated as `oklch(65% 0.13 h)`.
- Use colour to mean something consistent across the page, never as decoration. Check that text contrast meets WCAG AA in both themes.

Surfaces:

- Cards get a 1px border in a low-contrast neutral, a 10–14px radius and at most a faint shadow.
- Avoid boxes inside boxes and full-width rules under every heading.
- Badges and tags are small pills, with a tinted background and the hue's text colour, not solid fills.

Layout:

- Lead with a hero: a one-line title, a one-sentence summary, and a row of key facts (status, owner, decision needed).
- Then use a short, sticky in-page table of contents on wide screens, CSS grid for card groups, and a single column on narrow screens.

Diagrams (inline SVG):

- Hand-place a clean grid: align boxes to shared rows and columns, and give them equal sizes and even gaps.
- Boxes have rounded corners (rx 10), a tinted fill and a border in the same hue. One hue per kind of thing, matching the page's legend.
- Use orthogonal or gently curved connectors with small arrowheads coloured `currentColor`. Put labels on a background chip so lines never cross the text.
- Size text with the page's font, 13–14px, and never let it overflow its box: size the boxes for the longest label.
- Set `viewBox` with `width: 100%`. Give the diagram a `<title>` and a caption underneath, and style every fill and stroke through CSS variables so it follows the theme.
- Prefer several small focused diagrams (a timeline, a flow, a state machine) to one crowded one.

Before opening the page, look at it critically: the alignment, consistent spacing, nothing clipped or overlapping, and both themes readable through the toggle.

## Review feedback

- The browser can send selected page text to the agent (`Ctrl+S`) or let the user pick an element (`Ctrl+K`). Tell the user they can add their question or comment in the agent conversation after sending the selection.
- Do not imply those sends create persistent, page-anchored annotations or a multi-comment review queue; the browser does not provide that workflow today.

## Limits

- `herdr-web-browser` and a running Herdr app are required. The browser uses its own Nix-managed Chromium binary and Herdr-owned state profile; never run `import-logins` or import user cookies for plan review.
- Keep generated pages in `/tmp/opencode/plans/` unless the user asks to save or share them elsewhere.
