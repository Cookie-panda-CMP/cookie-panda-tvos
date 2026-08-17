# SDK changelog

One file per released version: `<MAJOR.MINOR.PATCH>.md`. **Per-SDK** — it records
what changed *in this SDK*, so you don't have to read the monorepo-wide
`/changelog/unreleased.md` to find out.

**When you change this SDK you MUST:**

1. Bump the SDK's version (see the SDK README for where it lives).
2. Add or update `changelog/<new-version>.md` here.
3. Add the same entry to the repo-wide `/changelog/unreleased.md`.

Write it for the next agent, not for a release announcement. State what was
broken and *how it presented*, not just what you changed — a symptom is what
someone will actually search for. If a bug was invisible in the UI, or a build
passed while the feature was broken, say so explicitly.
