# Contests — design

A sixth section of tutme: the algorithms competitive programming runs on, taught the way the rest of the
site teaches — built, run, and checked against numbers.

## Intent, and why now

Guide part 5, *Data structures and algorithms*, ends at topological sort. Eleven lessons in, a reader can
sort, binary search, slide a window, walk a graph and order a DAG — and then the site stops, exactly where
the interesting algorithms start. There is no disjoint-set structure anywhere on the site, no Fenwick tree,
no Dijkstra, no modular arithmetic, no dynamic programming beyond edit distance.

That gap is the largest remaining one in the curriculum, and it is the body of technique a reader needs
before they can read other people's systems code with any confidence. Competitive programming is where that
technique is written down.

**The track is about the algorithms, not about contest placement.** Contests are the motivation and the
source of the problems; they are not the measure. A reader finishes a lesson having written the algorithm,
understood why it is correct, and seen what it costs — not having memorised a template. This follows the
site's standing claim: you don't understand it until you've built it.

## Goals

- Cover the algorithms a contest assumes and part 5 does not teach.
- Every algorithm written from nothing in Zig, run, and tested — no library doing the interesting part.
- Every complexity claim backed by a measurement on the page, not an assertion.
- Each lesson carries one worked problem with its own input and expected output.
- A reader who finishes can pick up a contest problem and recognise what it is asking for.

## Non-goals

- **Not a contest trainer.** No timers, no rating simulation, no speed drills.
- **Not a template library.** A reader who copies a template without understanding it has got nothing from
  the track, and the pages should not make that the easy path.
- **Not a replacement for part 5.** The track begins where part 5 ends and links back rather than repeating.

## Anti-goals

Things that would make this a failure even if every page builds:

- Duplicating part 5's eleven lessons under new titles.
- Pages that state a complexity without showing it — the site's credibility rests on checkable numbers.
- Copied problem statements. Every problem is written for this site (see Constraints).
- A track so long it never finishes. Ten stages is the budget.

## Constraints

- **Zig 0.17.0**, the version the rest of the site targets.
- **Original problems only.** Codeforces, ICPC, AtCoder and Project Euler statements are their authors'
  work and are not ours to reproduce. Every problem on the track is written for it. Where a lesson teaches
  a technique a well-known problem made famous, it may name that problem and link to it, and then pose its
  own.
- **One runnable step per lesson**, under `code/projects/contests/steps/NN-name/`, matching the existing
  convention (`code/steps/` is the Guide; `code/projects/gfx/steps/` is Maths; `code/projects/ai/steps/` is AI).
- **The accent must pass `tests/contrast.test.ts`** against the stylesheet's neutrals in both modes, like
  the three sections that already have one.
- **Lessons append to the Course**, after the AI stages, as `groups.learn` already does for every section.
- Site-wide rules still apply: moving ideas get their own looping animation, drawings carry grids, and a
  lesson's code group lists only the files that lesson adds or changes.

## Approaches

**A · A sixth section, algorithms in depth.** *(chosen)* Its own hub, accent and ten stages, beside Guide,
Projects, Maths and AI. Costs a new section and roughly fifty lessons. `src/groups.ts` already notes the
header fits six items on a tablet, so the chrome does not have to change. Gives the material room to be
taught rather than listed, and the track reads as a peer of Maths and AI rather than an appendix.

**B · Extend Guide part 5.** Add the missing algorithms to *Data structures and algorithms*. Cheapest, no
new section — but it buries fifty lessons inside one part of thirteen, and part 5 would become larger than
the rest of the Guide put together. Rejected on proportion.

**C · A contest-drill track.** Pattern recognition, templates, fast I/O, timed practice. Rejected: it
optimises for a score rather than for understanding, which is the opposite of the site's premise, and it
would date quickly as contest fashions move.

## Levels

A stage is a subject; a level is how hard the lesson is. Every lesson carries one of three, and they are a
promise about what it will take rather than decoration:

- **Warm-up** — you could reach it with part 5's tools once you have seen the idea. The algorithm is short
  and the proof fits in a paragraph.
- **Standard** — the technique a contest assumes you already have. Most of the track sits here.
- **Hard** — needs a non-obvious insight, a heavier structure, or an argument that takes real care.

**Why levels and not just order.** Every stage spans all three, so there is a second way through the track:
take the warm-up lesson of all ten stages first and you have met every subject in a tenth of the work, then
come back for the standard pass and the hard one. A reader who only ever wants to recognise what a problem
is asking for can stop after the first pass and have got something whole. Ordering alone cannot offer that,
because it forces depth before breadth.

The hub page shows the three passes as routes, and each stage's entry shows how its lessons split.

**What it costs to build.** A `level` field in a contests page's frontmatter, validated in
`src/schemas.ts` the way `group` and `order` already are — one of the three names, or the build fails. The
lesson layout renders it as a badge beside the title. Nothing else on the site needs to change: the other
five sections simply do not carry the field.

## The stages

Ten, matching AI's ten. Roughly four to six lessons each, so about fifty in total.

1. **Problems and budgets** — reading constraints to pick a complexity budget; what 10⁸ operations actually
   costs, measured; fast input in Zig without an allocator in the hot loop; testing a solution against your
   own cases. The stage that makes the rest usable.
2. **Disjoint sets** — union-find, union by size, path compression, the amortised cost and why it is almost
   constant; Kruskal's minimum spanning tree as the payoff.
3. **Range queries** — prefix sums revisited from part 5, then Fenwick trees, segment trees, lazy
   propagation, and sparse tables for idempotent queries.
4. **Shortest paths** — BFS, 0-1 BFS, Dijkstra with a binary heap, Bellman-Ford and negative cycles,
   Floyd-Warshall. Builds directly on part 5's graphs.
5. **Flows and matching** — max flow by Edmonds-Karp, min cut, bipartite matching. The one stage a reader
   may skip without breaking later ones, and the page says so.
6. **Dynamic programming** — the families rather than a list of problems: knapsack, longest increasing
   subsequence, grid and interval DP, bitmask DP, digit DP. Each presented as a recurrence first and a loop
   second.
7. **Numbers** — the sieve, gcd and the extended version, modular arithmetic and modular inverse, fast
   exponentiation, binomials under a modulus, the Chinese remainder theorem.
8. **Strings** — string hashing and its collision risk stated honestly, KMP, the Z function, suffix arrays.
   Links back to part 5's text search, tries and edit distance.
9. **Geometry** — points and vectors from the Maths track, the cross product as the one primitive, segment
   intersection, convex hull, and a sweep.
10. **Greedy and games** — when an exchange argument holds and when it quietly does not, then impartial
    games, Nim, and Grundy numbers.

## Practice

A lesson teaches one problem and solves it on the page. That is enough to understand the algorithm and not
nearly enough to own it, so each stage ends with a **practice page**: six to ten further problems on that
stage's technique, for a reader who wants the repetition. Reading the track without touching them is a
complete path; the practice pages are explicitly optional and say so.

Each problem carries:

- a statement, written for this site like every other one here
- its level, from the three above
- sample input and the exact expected output
- a scaffold in the stage's practice step — a source file with the signature and the test already written,
  and the body left empty
- a reference solution behind a disclosure, so a reader cannot read it by accident but never has to be
  stuck with nowhere to go

**The reader checks themselves by running the tests**, not by comparing against prose. `zig build test` in
the practice step passes when their solution is right. That is the same standard the rest of the site holds
itself to, pointed at the reader's code instead of ours.

**One practice step per stage, not one per problem.** Ten stages means ten extra steps holding six to ten
source files each, rather than sixty-odd steps. Steps go from about 254 to about 264, and a full
`check-steps` run to roughly 50 minutes, instead of the 75 the per-problem version would cost.

## Decisions I made, for checking

- **Section label: "Contests".** Short, like *Maths* and *AI*, which the sidebar's switch needs — it gives
  each section an equal slice of 300px.
- **Section key `contests`, code under `code/projects/contests/`.**
- **Accent: rose, `oklch(0.5 0.17 350)` light and `oklch(0.8 0.11 350)` dark.** The free hue. Cobalt is 262,
  Projects 150, Maths 195, AI 300, and the brand orange is 40; rose at 350 sits 50° off the orange, wider
  than the 45° already between Projects and Maths.

  Measured against the stylesheet's neutrals with `src/contrast.ts`, the same method
  `tests/contrast.test.ts` uses — light 6.33 on `--bg`, 5.92 on `--surface`, 5.69 on its own soft tint;
  dark 9.51, 8.74 and 4.71. The thin pair is the accent on its soft tint, as it is for every section:
  Projects and Maths sit at 4.75 there and AI at 4.59, so rose is in the pack rather than below it. A first
  attempt at `oklch(0.78 0.12 350)` for dark measured 4.55 on that pair, which passes but is the tightest
  on the site; lightening it to 0.8 and dropping the chroma to 0.11 bought the headroom back.
- **Flows (stage 5) is marked skippable** on its own hub entry, because nothing after it depends on it.
- Stage 1 exists because without it the track is a list of algorithms; with it, a reader knows which one to
  reach for.

## What this costs

About fifty new lessons plus ten practice pages, and about sixty new Zig steps, taking the repo from 204
steps to roughly 264. That pushes a full `scripts/check-steps.ts` run from about 39 minutes to about 50.

## Left to the builder

- The exact lesson split inside each stage, within the four-to-six budget, and each lesson's level —
  subject to every stage having at least one warm-up, so the breadth-first pass is complete.
- Each problem's story and numbers, taught and practice alike, subject to being original and checkable.
- How many practice problems each stage carries, within the six-to-ten budget.
- Which figures animate, following the site's rule that a moving idea gets its own looping animation.
