# Section identity and track framing

**Status:** awaiting approval. Nothing is built from this yet.

## Why

The site is a computer science school that teaches by building. Its look and its words still come from one of its
projects: a terminal racing game, with riders, a road and a peloton. That was right when the Zig course was the
whole site. It is not right now, when a reader arriving at `maths/vectors` or `ai/statistics` meets game vocabulary
for material that has nothing to do with the game.

The decision already taken: **cycling stays in the teaching material and the frame around it changes.** This is not
a de-theming. The racing game is a real project and the Guide teaches Zig through it.

## What the words actually look like

Counted on 29 December 2026, pages mentioning rider / cycling / peloton / bike / race / tour / sprint / pedal:

| Section | Pages with the vocabulary | Of |
| --- | --- | --- |
| Guide | 68 | 68 |
| Course | 78 | 205 |
| Projects | 14 | 42 |
| AI | 11 | 48 |
| Maths | 10 | 52 |
| Start | 3 | 4 |

The Guide is saturated because the racing game *is* its project; every part builds a piece of it. Maths and AI are
already almost free of it. So the problem is not that cycling is everywhere - it is that the shared frame (one
accent colour, one voice, one hero) says "game" to sections that are not the game.

That supports doing nothing to the Guide's words and little to anyone's.

## Goals

- A reader landing in any section can tell which part of the school they are in, without reading the breadcrumb.
- The umbrella reads as computer science, not as a game.
- The Guide keeps its identity: the game is its subject, not an embarrassment.

## Non-goals

- Rewriting the cycling vocabulary out of the Guide or the Course.
- A new logo, wordmark or typeface. Agama and Geist stay.
- Touching the home page's hero copy, which was settled separately.

## Anti-goals

Things that would make this a failure even if it shipped:

- Any drop below the contrast the stylesheet promises. `src/styles/docs.css` documents every ratio in its header and
  the site holds AA with room to spare; a section colour that quietly breaks that is worse than no section colour.
- Five sections that look like five different websites. This is one school with rooms in it.
- Per-section CSS that later figure or component work has to think about. Sections set tokens; components keep
  reading the same token names they read today.

## Constraints

- **`data-section` already exists** on every built page (verified in `dist/client`), and no CSS uses it yet. So A
  needs no structural change: it is a token override per section.
- **The contrast contract** in the header of `src/styles/docs.css` is the binding one: 4.5:1 for text, with the
  current values listed role by role, light and dark.
- `src/groups.ts` already gives every section and every one of its 13 + 7 + 9 + 10 groups an icon. The information
  needed to tell sections apart is there; nothing in the design has to invent it.
- Five sections: Guide, Projects, Maths, AI, Course.

## Approaches

**A. Per-section visual identity.** Each section gets its own accent, applied through the `data-section` attribute
that is already on the page. Cheap, reversible, and it touches no page's words.

**B. Per-track framing.** Each section's hub page (`src/pages/*/index.md`, all five exist) says plainly what that
track is and who it is for, in computer-science terms, so the frame is carried by words and not only by colour.

**C. A full design system.** Tokens, components, documentation, the lot. Rejected for now: the site already has a
coherent token layer and a documented contrast contract, so most of C's value is already banked, and the rest is
cost without a reader-visible gain.

**Chosen: A, then B.** A first because it is the cheapest thing that makes the school legible, and because it can
be judged by looking. B second because once each room has a colour, the words that introduce it have somewhere to
sit.

## The design

### A: section accents

One accent per section, set on `[data-section="..."]`, overriding `--accent` and `--accent-soft` only. Everything
else - `--brand` (Agama's orange, the road and the rider), the neutrals, the status colours - is untouched and
shared, which is what keeps the five rooms in one building.

Hue is chosen per section; **lightness is tuned per hue rather than held fixed**, because rotating hue alone does
not preserve contrast. Measured: at the site's own lightness and chroma, a teal accent falls to **4.42:1** on
`--surface`, under the 4.5 floor. The values below were each computed and checked.

| Section | Light | On `--bg` / `--surface` | Dark | On `--bg` / `--surface` |
| --- | --- | --- | --- | --- |
| Guide, Course | `oklch(0.5 0.19 262)` (unchanged) | 5.97 / 5.72 | `oklch(0.78 0.12 262)` | 9.21 / 8.46 |
| Projects | `oklch(0.5 0.15 150)` | 5.30 / 5.08 | `oklch(0.78 0.11 150)` | 9.73 / 8.94 |
| Maths | `oklch(0.49 0.13 195)` | 5.26 / 5.03 | `oklch(0.78 0.11 195)` | 9.75 / 8.95 |
| AI | `oklch(0.5 0.19 300)` | 6.31 / 6.04 | `oklch(0.78 0.12 300)` | 8.98 / 8.25 |

The Guide and the Course keep today's cobalt: the Guide because the game is its subject and the cobalt is the
lizard, the Course because it spans every section and so should not claim one section's colour. That leaves three
new colours, not five.

`--accent-soft` moves with each accent, keeping its current relationship to it.

**My call, flagged:** Guide and Course sharing a colour is a decision, not an oversight. The alternative is a fifth
hue for the Course, which would say the Course is a sibling of Maths rather than the thing that contains it.

### B: track framing

Each of the five hub pages opens with one short paragraph in the same shape: what this track teaches, what you can
do at the end of it, and what it assumes. Written in computer-science terms. The Guide's says that it teaches Zig
by building a terminal racing game - naming the game as the vehicle rather than leaving a reader to infer a theme.

No new page type, no new component: these are five existing files.

## What is left to the builder

- Whether the accent also tints the sidebar's section switch, or only the page body. Worth trying both and keeping
  the quieter one.
- Where exactly `--accent-soft` lands per hue; the relationship to `--accent` is fixed, the rounding is not.
- The wording of the five paragraphs in B, within the shape above.

## How it gets checked

- Every accent's contrast recomputed and written into the header of `src/styles/docs.css`, as the existing ratios
  are. The script used to compute them is in the scratchpad and should move into the repo if the figures are going
  to be maintained.
- A page from each section looked at in both light and dark mode.
- `pnpm check`, `pnpm test`, `pnpm build`.
