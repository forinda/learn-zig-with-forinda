// The stylesheet's header promises a contrast ratio for every pair of colours the pages put together, and those
// promises are the reason the site is readable. Nothing checked them: they were worked out once, by hand, and
// written down. These tests read the tokens out of the stylesheet itself and recompute every pair.
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import test from 'node:test'
import { contrast, oklch, tokens } from '../src/contrast.ts'

const css = readFileSync(new URL('../src/styles/docs.css', import.meta.url), 'utf8')

/** The pairs the header lists: the text colour, the colour behind it, and where it is used. */
const pairs: [string, string][] = [
  ['--fg', '--bg'],
  ['--fg', '--surface'],
  ['--muted', '--bg'],
  ['--muted', '--surface'],
  ['--accent', '--bg'],
  ['--accent', '--surface'],
  ['--accent', '--accent-soft'],
  ['--on-accent', '--accent'],
]

test('a known colour converts and compares as the stylesheet says it does', () => {
  // --accent on --bg, light. The header rounds this to 6.0 and the computed value is 5.97; neither is wrong.
  const measured = contrast(oklch(0.5, 0.19, 262), oklch(0.985, 0.005, 265))
  assert.ok(Math.abs(measured - 5.97) < 0.05, `expected about 5.97, got ${measured.toFixed(2)}`)
})

test('every pair the stylesheet promises still holds, light and dark', () => {
  const thin: string[] = []
  for (const mode of ['light', 'dark'] as const) {
    const colours = tokens(css, mode)
    for (const [ink, behind] of pairs) {
      const a = colours.get(ink)
      const b = colours.get(behind)
      assert.ok(a && b, `${mode}: ${ink} or ${behind} is missing from the stylesheet`)
      const ratio = contrast(a, b)
      if (ratio < 4.5) thin.push(`${mode}: ${ink} on ${behind} is ${ratio.toFixed(2)}`)
    }
  }
  assert.deepEqual(thin, [])
})
