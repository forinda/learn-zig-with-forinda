// The stylesheet's header promises a contrast ratio for every pair of colours the pages put together, and those
// promises are the reason the site is readable. Nothing checked them: they were worked out once, by hand, and
// written down. These tests read the tokens out of the stylesheet itself and recompute every pair.
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import test from 'node:test'
import { accents } from '../src/groups.ts'
import { contrast, mixOklab, oklch, parseOklch, tokens, type Rgb } from '../src/contrast.ts'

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

/**
 * The sections' own accents, read from where they are declared. theme-docs puts each on `<body>` as `--td-accent`
 * and mixes `--td-accent-soft` from it at 12% over the background, and src/styles/docs.css derives its own
 * `--accent` and `--accent-soft` from those two, so these colours are what a reader of those pages actually meets.
 */
test('every section accent clears 4.5 on bg, on surface, and under the text that sits on it', () => {
  const thin: string[] = []
  for (const [section, pair] of Object.entries(accents)) {
    for (const mode of ['light', 'dark'] as const) {
      const neutrals = tokens(css, mode)
      const accent = parseOklch(pair[mode])
      const soft = mixOklab(accent, neutrals.get('--bg')!, 0.12)
      const checks: [string, Rgb][] = [
        ['--bg', neutrals.get('--bg')!],
        ['--surface', neutrals.get('--surface')!],
        ['its soft tint', soft],
      ]
      for (const [name, behind] of checks) {
        const ratio = contrast(accent, behind)
        if (ratio < 4.5) thin.push(`${section}, ${mode}: the accent on ${name} is ${ratio.toFixed(2)}`)
      }
      const onIt = contrast(neutrals.get('--on-accent')!, accent)
      if (onIt < 4.5) thin.push(`${section}, ${mode}: --on-accent on the accent is ${onIt.toFixed(2)}`)
    }
  }
  assert.deepEqual(thin, [])
})

test('a section declares both modes, so it cannot be teal by day and cobalt by night', () => {
  for (const [section, pair] of Object.entries(accents)) {
    assert.match(pair.light, /^oklch\(/, `${section} has no light accent`)
    assert.match(pair.dark, /^oklch\(/, `${section} has no dark accent`)
  }
})

test('the Guide, the Course and the home page keep the cobalt', () => {
  assert.deepEqual(Object.keys(accents).sort(), ['ai', 'contests', 'maths', 'projects'])
  const home = readFileSync(new URL('../src/styles/home.css', import.meta.url), 'utf8')
  assert.ok(!/--accent(-soft)?:/.test(home), 'home.css should read the accent, never set it')
})
