// The home page states how much of each track there is. Those numbers are counted, not estimated, so they go stale
// the moment a step is added — and a landing page quietly claiming the wrong size is worse than one claiming none.
// Each count below is read back out of the layout and compared with the pages themselves. Run with `pnpm test`.
import { test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { ai, contests, maths, parts, projects } from '../src/course.ts'
import { mdUnder } from './rules.ts'

const LAYOUT = fileURLToPath(new URL('../src/layouts/home-layout.tscl', import.meta.url))
const PAGES = fileURLToPath(new URL('../src/pages/', import.meta.url))

const layout = readFileSync(LAYOUT, 'utf8')
const under = (dir: string) => mdUnder(PAGES + dir).length

/** Every `13 parts, 67 steps` style line in the track grid, in the order they appear. */
const counts = [...layout.matchAll(/<p class="track-count">([^<]+)<\/p>/g)].map((m) => m[1].trim())

test('the home page names one count for each of the six tracks', () => {
  assert.equal(counts.length, 6)
})

test('the track counts match the pages they describe', () => {
  const want = [
    `${parts.length} parts, ${under('guide')} steps`,
    `${projects.length} projects, ${under('projects')} steps`,
    `${maths.length} sections, ${under('maths')} steps`,
    `${ai.length} stages, ${under('ai')} steps`,
    `${under('learn')} lessons`,
    `${contests.length} stages, ${under('contests')} steps`,
  ]
  assert.deepEqual(counts, want)
})

test('the lesson total in the Guide-and-Course section matches the lessons', () => {
  const lessons = under('learn')
  assert.match(
    layout,
    new RegExp(`${lessons} of them, across the language, the projects, the AI and the contest algorithms`),
    `the "two sides" section should say ${lessons} lessons`,
  )
})

test("every claim in the proof band points at a page that makes it", () => {
  // The claims are quoted from steps. If a claim's page moves, the link check catches the href; this catches the
  // number being changed on the page without the home page following.
  const claims: [string, string, string][] = [
    ['ai/stories/37-where-the-time-goes.md', '16,862 ms &rarr; 215 ms', '16,862 ms a batch at the start, 215 ms now'],
    ['ai/stories/36-adjective-order.md', 'network 100% &middot; counting 50%', 'it lands on **50%**'],
    ['projects/redis-server/04-persistence.md', '199 vs 5,203 writes a second', '**26 times faster**'],
  ]
  for (const [page, onHome, onPage] of claims) {
    assert.ok(layout.includes(onHome), `the home page should still show "${onHome}"`)
    const text = readFileSync(PAGES + page, 'utf8')
    assert.ok(text.includes(onPage), `${page} should still say "${onPage}"`)
  }
})
