# Plan: Migrate docs to Diataxis framework

**Status:** Not started
**Goal:** Learn and apply Diataxis as a documentation system that transfers to professional platform/DevOps work.

## Why Diataxis

Diataxis organizes docs into four categories based on two axes (learning/working, theory/practice):

- **Tutorials** — learning-oriented, practical. Walk the reader through a complete exercise. Prioritize the journey, not efficiency.
- **How-to guides** — task-oriented, practical. Solve a specific problem. Assume competence. Goal-directed, no narrative.
- **Reference** — information-oriented, theoretical. Describe the system as it is. Dry, complete, structured. Updated in place.
- **Explanation** — understanding-oriented, theoretical. Explain why things are the way they are. Context, rationale, tradeoffs.

Core insight: mixing categories makes all of them worse. A tutorial that stops to explain theory loses momentum. A reference doc with step-by-step procedures is hard to scan.

Widely adopted in professional settings (Django, Kubernetes, Cloudflare, Stripe). Learning it here means applying the same vocabulary and structure at work.

## Current state

| File/dir | Lines | Diataxis mapping | Notes |
|---|---|---|---|
| `docs/history/` (22 files) | ~4,800 | Mix of Tutorial + How-to | Step-by-step build logs, written as-you-go. Heavy, detailed, drifting from reality. |
| `docs/setup.md` | 509 | Tutorial | "Build from scratch" guide. Closest to a proper Diataxis tutorial. |
| `docs/operations.md` | 400 | Mix of Reference + How-to | Config tables (reference) interleaved with troubleshooting steps (how-to). |
| `docs/adr/` (4 files) | ~75 | Explanation | Decision records. Already fits cleanly. |
| `docs/network/addressing.md` | 25 | Reference | Source of truth for LAN IPs. Clean. |
| `docs/plans/` | ~98 | Outside Diataxis | Project management, not documentation. Keep separate. |
| `README.md` | 88 | Entry point | Not a Diataxis category — it's the front door. |
| `AGENTS.md` | ~50 | Outside Diataxis | Tooling config, not human docs. |

## Proposed structure

```
docs/
├── README.md                 # Index: what's where, link to each category
├── tutorials/                # "Follow along to learn"
├── how-to/                   # "Solve a specific task"
├── reference/                # "Look up facts"
│   └── network/
├── explanation/              # "Understand why"
│   └── adr/
├── plans/                    # Outside Diataxis — future work
└── history/                  # Archive — frozen build logs (or delete)
```

## Open questions (answer before starting)

### 1. What to do with `docs/history/`?
Options:
- **a) Archive in place.** Keep `history/` as-is, outside the Diataxis structure. It's frozen context, not living docs. No maintenance.
- **b) Distill and delete.** Extract any still-useful procedures into how-to guides, delete the rest. High effort, clean result.
- **c) Distill and archive.** Same as (b), but move originals to `history/` instead of deleting.

### 2. How to split `operations.md`?
It's currently ~400 lines mixing reference tables and how-to procedures. Options:
- **a) Split into two files.** `reference/operations.md` (config, ports, paths) and `how-to/troubleshooting.md` (procedures).
- **b) Split into many files.** One how-to per task ("rotate-tls.md", "update-gravity.md", etc.) plus reference files per service.
- **c) Leave monolithic.** Keep it as one file, just move it to `how-to/` and accept the mix.

### 3. Where does `setup.md` go?
It's a tutorial today, but it's also the disaster recovery runbook. Options:
- **a) `tutorials/setup-from-scratch.md`** — treat it as a learning exercise. Write a separate, shorter `how-to/rebuild.md` for DR.
- **b) `how-to/setup.md`** — treat it as a procedure, not a tutorial. Loses the learning angle.
- **c) Keep both.** Tutorial for learning, how-to for "my SD card died."

### 4. Should we add a `docs/README.md` index?
A short file listing all four categories with one-line descriptions and links. Acts as a navigation aid. Low effort, high value. (Probably yes.)

### 5. Migrate all at once or incrementally?
- **a) All at once.** Restructure directories, move files, update links. Clean cut, one commit.
- **b) Incrementally.** Set up the directory structure and `docs/README.md` now. Reclassify existing docs as they're touched. Slower but less disruptive.

## Non-goals

- Don't rewrite content. The migration is about structure, not prose.
- Don't invent docs that don't exist yet. Restructure what's there.
- `plans/` stays outside Diataxis — it's project management, not documentation.
- `AGENTS.md` stays at repo root — it's tooling config.
