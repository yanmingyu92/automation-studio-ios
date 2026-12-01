---
name: product-prioritization
description: Rank work for the focus app from readiness blockers, real defects, and labelled market data, and write issues that one pull request can close
type: prompt
whenToUse: When grooming the backlog, choosing what to build next, scoping a polish pass, or converting QA, review, or market findings into issues
---

Read the root `AGENTS.md` and `.agents/knowledge/bot-team.md`. Confirm the focus app from the pinned `Team focus` issue.

1. Collect state before judging. Run `python3 Release/activation_status.py --app <App>` for blockers, list open issues and pull requests with `gh`, and read the latest `Growth/Output` analysis if one exists. Note the date of every input; stale data is a reason to refresh, not to guess.
2. Sort candidates into: release blockers; primary-flow defects; purchase, paywall, and restore clarity; first-session experience; accessibility and large-text layouts; growth experiments. Work in that order unless a lower item is far cheaper and clearly valuable.
3. Score each candidate on reach (how many users meet it in the first session), severity or upside, confidence (observed, measured, or inferred), and cost in pull requests. Prefer observed over inferred. State the score inputs in the issue so the ranking can be challenged.
4. Split anything larger than one pull request. An issue is ready only when it has a user-visible outcome, acceptance criteria checkable on a device, and an explicit out-of-scope list.
5. Check for duplicates and for work already in progress before creating an issue. Update an existing issue rather than opening a second one.
6. Money decisions stay with the owner. For price, products, or free-tier limits, write the evidence, one recommendation, and the expected effect, label the issue `needs-owner`, and do not dispatch it.
7. Revenue and installs come only from real App Store Connect exports through `python3 Growth/growth.py metrics`. With no export, say there is no data.

Finish with the ranked list, the reason for the top three, what was dispatched, and open owner questions.
