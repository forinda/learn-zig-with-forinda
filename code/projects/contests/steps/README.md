# Contests steps

One step per lesson, `NN-slug/`, plus one practice step per stage holding that stage's scaffolds and their tests.

Unlike every other track here, these steps do not build on each other and this track keeps **no diffs**. The Guide
and each project are one program growing a step at a time, so the patch between two steps is the lesson. A contests
step is a different algorithm: the patch from Dijkstra to Bellman-Ford is a rewrite, not something to read.

`stepRoots()` in `scripts/check-steps.ts` gives this root no `diffs` path, so `pnpm diffs` and `pnpm diffs --check`
skip it. `scripts/steps.test.ts` holds that in place.
