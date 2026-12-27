// The figures on Choosing words well are drawn from src/choose.ts. Its numbers are the model's own, printed by
// `zig build run -- row`, so a drawing that disagrees with the row the page prints is a bug in the drawing.
import assert from 'node:assert/strict'
import test from 'node:test'
import { atHeat, nucleus, rest, row, shares, topK } from '../src/choose.ts'

/** The shares `row` mode printed beside each score, which the page quotes. */
const printed = [
  0.4965, 0.1629, 0.1178, 0.0262, 0.016, 0.0148, 0.0098, 0.0092, 0.006, 0.0059, 0.0057, 0.0049, 0.0045, 0.0044,
]

test('at heat 1 the shares are the ones the model printed', () => {
  const at1 = atHeat(1)
  assert.equal(at1.length, row.length + 1, 'the 14 pieces and the tail as one bar')
  printed.forEach((share, at) => assert.ok(Math.abs(at1[at]! - share) < 5e-4, `${row[at]!.piece}: ${at1[at]} vs ${share}`))
  assert.ok(Math.abs(at1[row.length]! - rest) < 1e-9, `the tail should hold ${rest}, holds ${at1[row.length]}`)
})

test('every way of choosing still adds to 1', () => {
  const adds = (xs: number[]) => Math.abs(xs.reduce((a, b) => a + b, 0) - 1) < 1e-9
  for (const heat of [0.1, 0.5, 1, 1.5, 2]) assert.ok(adds(atHeat(heat)), `heat ${heat}`)
  for (const k of [1, 5, 10, 15]) assert.ok(adds(topK(atHeat(1), k)), `k = ${k}`)
  for (const p of [0.5, 0.9, 1]) assert.ok(adds(nucleus(atHeat(1), p).kept), `p = ${p}`)
})

test('choosing keeps the row the same length, so a drawing cannot drop a bar', () => {
  const field = atHeat(1)
  assert.equal(field.length, 15)
  for (const k of [1, 5, 15]) assert.equal(topK(field, k).length, field.length, `k = ${k}`)
  for (const p of [0.5, 0.9, 1]) assert.equal(nucleus(field, p).kept.length, field.length, `p = ${p}`)
})

test('heat sharpens and flattens, as the page says it does', () => {
  assert.ok(atHeat(0.1)[0]! > 0.99, 'at heat 0.1 the top piece takes almost the whole roll')
  assert.ok(atHeat(2)[0]! < atHeat(1)[0]!, 'heat 2 is flatter than heat 1')
  assert.equal(atHeat(0)[0], 1, 'at heat 0 the highest score always wins')
})

test('top-p keeps more of a flat row than of a peaked one', () => {
  const peaked = shares([10, 2, 2, 2])
  const flat = shares([3, 2.9, 2.8, 2.7])
  assert.ok(nucleus(flat, 0.9).count > nucleus(peaked, 0.9).count)
  // The page's own claim about this row: p = 0.9 does not need many of the 15 bars.
  assert.equal(nucleus(atHeat(1), 0.9).count, 5)
})

test('top-k keeps exactly k, even when chances tie', () => {
  assert.equal(topK([0.4, 0.3, 0.3], 2).filter((x) => x > 0).length, 2)
  for (const k of [1, 3, 7]) assert.equal(topK(atHeat(1), k).filter((x) => x > 0).length, k)
})
