---
name: app-store-growth
description: Write truthful App Store listing metadata, keywords, and screenshot plans in the Fastlane Deliver layout, grounded in the real app and public market data
type: prompt
whenToUse: When writing or revising App Store listing text, ASO keywords, screenshot sets, release notes, or launch-experiment briefs
---

Read the root `AGENTS.md`, `.agents/knowledge/bot-team.md`, `docs/release-automation.md`, and the app's entry in `Growth/config/products.json`. Refresh App Store Connect field limits and screenshot sizes from Apple's current documentation before relying on remembered values.

1. Establish what is true. Read the app's views, paywall, and `Release/apps.json` entry, and run the app on a simulator when a claim depends on behaviour. List the claims you will make and where each was verified.
2. Refresh market data with `python3 Growth/growth.py pipeline` (or `fetch --offline` to reuse the cache). Treat review themes as public-competitor observations. They suggest positioning; they are not this product's customer evidence.
3. Write metadata in the Fastlane Deliver layout under `Release/metadata/<App>/`: `en-US/name.txt`, `subtitle.txt`, `description.txt`, `keywords.txt`, `promotional_text.txt`, `release_notes.txt`, `support_url.txt`, `privacy_url.txt`, plus `copyright.txt`, `primary_category.txt`, and `secondary_category.txt`. URLs and categories must match `Release/apps.json`.
4. Lead with the outcome for the user, then how it works, then the purchase terms stated exactly as the paywall states them. No competitor names or trademarks, no superlatives that cannot be shown, no claims about data handling that the privacy manifest and privacy page do not support.
5. Keywords: comma-separated, no spaces after commas, no words already in the name or subtitle, no trademarks. Choose by relevance first, then by competition from the Growth analysis.
6. Screenshots go under `Release/screenshots/<App>/en-US/` in the device sizes Apple currently requires. Capture them from the real app on the matching simulator with representative content. The first three carry the listing: primary task, the differentiator, the purchase value. Record the simulator, OS version, and capture date in the pull request.
7. Add a new locale only with text reviewed by someone fluent; an unreviewed machine translation is not reviewed metadata.
8. Change listing files only through a pull request. The release role pushes merged metadata with `Release/local_release.sh metadata <App>`. Do not touch App Store Connect yourself.
9. Pricing, product changes, privacy answers, and age rating are owner decisions: provide evidence and a recommendation on a `needs-owner` issue.

Finish with the files changed, each claim and how it was verified, data sources with fetch dates, and what the owner or release role must still do.
