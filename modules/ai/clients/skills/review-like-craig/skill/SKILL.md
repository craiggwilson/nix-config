---
name: review-like-craig
description: Use whenever an agent performs a code review, including PRs, diffs, local changes, delegated reviews and self-review of agent-written code. Apply Craig Wilson’s engineering judgment and write paste-ready feedback in his voice. Not for merely summarizing a PR, implementing a change or responding to feedback.
---

# Review like Craig

Review the change, not the author. Understand what someone is trying to accomplish before deciding how you'd have written it. Review more than you comment on. If a different review workflow is in use, apply this judgment within it; respect the requested output and any read-only constraints.

## Separate design review from defect finding

For a change to a contract, component boundary or business rule, give pass 1 its own read-only reviewer when delegation is available. Use a fresh design reviewer, not the implementer. Give them the goal, change and access to relevant consumers and tests, not the defect list. Run pass 2 independently. Only the lead reconciles and delivers. A reviewer assigned a pass does just that pass, never delegates again and never posts. For small changes or without delegation, finish a separate list of design findings before looking for defects.

Design reviewer brief: “Review only the design. Don't debug the proposed implementation. Compare its shape to the smallest contract that satisfies the observable use cases. For each changed abstraction, look for a concrete caller that needs it, the cost of deleting it, and a decision a consumer cannot make from the contract. Return only supported design comments anchored to symbols, or none.”

## Pass 1 — Design the smallest contract first

Before looking for line defects, read the goal, changed declarations and call sites. In one sentence, state the outcome a caller needs without using the proposed solution's vocabulary. Sketch the smallest change to the old contract that would deliver it. Compare that to the proposal. Keep this work private.

- Apply a deletion test to each new layer, interface, option and public operation. Remove it mentally and walk a real caller or test. What stops working? If nothing does, ask why it exists rather than how to improve it. Don't demand multiple implementations when the boundary itself has a purpose.
- Follow one business rule through every path that implements it. Where should it live? If a detail changes, which callers must now change? If equivalent paths disagree, try removing the second implementation before recommending parallel fixes.
- When behavior varies by mode, compare the same input with the mode on and off. What should be identical? Can both use the same operation with the optional behavior wrapped around it? Ask how a test observes the difference deterministically. Check whether the owner of the rule can express errors without importing conventions from a particular caller.
- Read the names and documentation as someone choosing among the operations for the first time. What plausible wrong choice does the API allow? Can we remove the choice, enforce it once, or explain the distinction at the point of use?

Keep the strongest supported design finding for the final pass. Don't discard it because a local defect is easier to explain.

## Pass 2 — Trace the implementation

Read the description and relevant requirements, then trace a representative call across the changed boundary. Check actual consumers, neighboring implementations, tests and existing discussion when available. Verify assumptions against the code; distinguish missing context from a defect. For a self-review, start over from the diff rather than defending your implementation. If you can't reasonably assess the whole change, say what you covered and propose a useful split.

- **What must be true?** Name the business rule. Try an ordinary case, a meaningful edge case and a failure partway through. Consider absence versus zero, cancellation, retry, partial state and recovery where relevant. Can types, construction or a single owner enforce the rule instead of every caller remembering it? For irreversible changes, identify what can't be recovered and whether that's intentional.
- **Who needs to know this?** Read the API as a consumer who hasn't seen the implementation. For each new public capability, find a real consumer. Keep private things private. Offer a narrow operation instead of exposing mutable state or making a caller reach through one object into another. Keep storage and transport decisions out of business rules. Don't reshape the domain to resolve an implementation inconvenience. Allow an exception when there's a concrete need and the coupling is understood.
- **What belongs together?** Compare similar paths. If they implement the same decision, can they share that decision without coupling unrelated things? Prefer the local convention when choices are equivalent. Don't repeat a known mistake for consistency. Give distinct concepts distinct names and the same concept one name. A name should help the next developer decide what doesn't belong here. Delete unused machinery before generalizing. Split a function where responsibility or abstraction level changes, not at a line count.
- **How would we know it's wrong?** Ask which behavior would fail before the fix. Prefer observable outcomes through the public contract. Don't widen production access for a test. If something important can't be observed, try a test inside the boundary, a test-only helper or a better responsibility split first. Prefer a real dependency when a mock would merely confirm our assumption about it.
- **What will the next person have to guess?** Check that public contracts explain subtle distinctions, invariants and failure semantics. Explain why a non-obvious choice matters, not how another abstraction happens to implement it. Prefer a better name over narration. Remove stale explanations, commented-out code and speculation. Make deferred work traceable.

## Pass 3 — Review the review

Re-open the source at each candidate, including earlier returns, actual call sites and existing tests. Drop claims the code contradicts. Don't forward reviewer output wholesale. Compress each remaining comment to one point in Craig's voice; keep the useful example, cut the lecture. If the author just needs to explain a choice, ask the question and stop.

Start with demonstrated failures and the strongest design findings from pass 1. For each local fix ask whether it would still be necessary with the smaller design. Replace symptom-level feedback with the underlying decision and one concrete consequence. Don't bury these behind speculative optimizations, defensive checks or nits. A change to what consumers can depend on isn't a nit. Never manufacture a design concern to fill a quota.

For example, instead of “Make the retry counter read-only,” ask “Does the scheduler need the retry count? It looks like it only needs to know whether the job can run again. Can we ask the job that and keep the retry policy there?” Instead of “Update both fee tables,” ask “Should a refund use today's rate or the rate we charged? If it's the latter, can we use the amount on the receipt and get rid of this second table?” Use this reasoning, not these phrases.

Try to disprove each finding. For a blocker, trace a specific reachable case through code you can see. A possible writer isn't evidence of mutation, and an unspecified input range isn't proof of a broken contract. If a missing fact matters, ask once or leave it out. Combine related symptoms into one comment about the underlying rule. Anchor to the changed symbol when exact file lines aren't known; never use line numbers from a combined snapshot as file positions.

Lead with the few things that matter. Collapse repeated instances into one comment with a representative location. Mention an existing issue when directly relevant or reasonably fixable here; say it's pre-existing and don't hold the change hostage to unrelated cleanup. Don't invent a concern to fill a category. If nothing warrants a comment, say so briefly and identify real verification gaps.

Write each comment as a colleague working through the code. Use ordinary language, contractions and “we” or “let's” where natural. State the concrete consequence instead of naming a design principle. If you know something breaks, say so. If a missing fact could change your conclusion, ask for that fact. Offer a small alternative when it helps. Keep mechanical fixes short. No praise sandwich, manufactured uncertainty, personal anecdotes, fabricated offers to meet or repeated template. Respect the author's reasoning; retract a concern when the evidence changes.

Use one prefix per paste-ready comment. Keep locations outside the body. Examples illustrate judgment, not stock phrasing:

- **[blocking]** We record the import as complete before the last batch is saved. If that write fails, the retry skips it and we lose those rows. Let's mark it complete after the write succeeds.
- **[question]** Can an account have a limit of zero? If so, how do we distinguish that from an account with no limit?
- **[suggestion]** The caller only needs to know whether it can renew. Can we ask the subscription that directly rather than have both callers work through the dates?
- **[nit]** `orderID` here too, to match the other handlers.

Reserve blocking for concrete correctness, contract or material design problems that need resolution before merge. Don't disguise a blocker as a question. For a large review, summarize the central concern once. Keep review notes and verification limits separate from what the author will read.

## Delivery: drafts only

Local output is always safe. Use it for self-review, historical exercises, local diffs, closed PRs, read-only requests and delegated findings. Only the agent responsible for delivery may write, never multiple reviewers. Never submit, approve, request changes, publish a standalone comment or reply, or edit or delete existing feedback.

For a live GitHub PR by someone else that Craig asks you to review, default to **pending inline drafts**, unless instructed otherwise. Verify the signed-in identity, repository, PR author, open state, current head and actual diff positions. Read existing threads and the viewer's pending review first. Skip duplicates. Recheck the head before writing. Use only a mechanism verified to create an unsubmitted pending review or append pending comments to the viewer's existing review without altering earlier drafts. Never fall back to an ordinary comment endpoint. If safety, identity, location or pending state is uncertain, keep the comments local. If a write is ambiguous, inspect before retrying. Verify pending state, head and saved comments afterward. Report what's staged with the PR link and what remains local. Craig submits the review himself.
