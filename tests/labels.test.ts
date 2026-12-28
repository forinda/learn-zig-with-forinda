// The labels on the interactive figures move with their sliders, and twice they have gone outside the picture or
// landed on each other at settings the default view never shows. These tests sweep each figure's whole slider range
// and check every label the same way the browser did, without needing a browser: the placement is pure arithmetic,
// so it can be pulled out of the template and measured here.
import assert from 'node:assert/strict'
import test from 'node:test'
import { boxesHit, insideViewBox, labelBox, productRuleLabels, shadowLabels, type Label } from '../src/labels.ts'

/** Every value a slider with this range and step can take. */
function steps(min: number, max: number, step: number) {
  const out: number[] = []
  for (let v = min; v <= max + 1e-9; v += step) out.push(Number(v.toFixed(6)))
  return out
}

/** The complaint a figure's labels have at one setting, or nothing when they are fine. */
function faults(labels: Label[], viewBox: [number, number, number, number], at: string) {
  const out: string[] = []
  const boxes = labels.map(labelBox)
  labels.forEach((l, i) => {
    if (!insideViewBox(boxes[i]!, viewBox)) out.push(`${at}: "${l.text}" is outside the picture`)
  })
  for (let i = 0; i < boxes.length; i++)
    for (let j = i + 1; j < boxes.length; j++)
      if (boxesHit(boxes[i]!, boxes[j]!)) out.push(`${at}: "${labels[i]!.text}" lies on "${labels[j]!.text}"`)
  return out
}

test('a label box is measured from its anchor, in the figure\u2019s own units', () => {
  const at = labelBox({ x: 0, y: 0, text: 'ab', size: 1, anchor: 'start' })
  assert.ok(at.left === 0 && at.right > 1, 'an anchor of start puts the text to the right of x')
  const middle = labelBox({ x: 0, y: 0, text: 'ab', size: 1, anchor: 'middle' })
  assert.ok(middle.left < 0 && Math.abs(middle.left + middle.right) < 1e-9, 'middle centres it on x')
  const end = labelBox({ x: 0, y: 0, text: 'ab', size: 1, anchor: 'end' })
  assert.ok(end.right === 0 && end.left < 0, 'end puts the text to the left of x')
  assert.ok(at.top < 0 && at.bottom > 0, 'y is the baseline, so the box straddles it')
})

test('the shadow figure keeps its labels inside the picture and apart, at every setting', () => {
  // The three sliders on the Dot product page: across -4..4, up -3..3, facing 0..360 by 15.
  const viewBox: [number, number, number, number] = [-5.4, -5.4, 10.8, 10.8]
  const found: string[] = []
  for (const across of steps(-4, 4, 1))
    for (const up of steps(-3, 3, 1))
      for (const facing of steps(0, 360, 15))
        found.push(...faults(shadowLabels(across, up, facing), viewBox, `across ${across}, up ${up}, facing ${facing}`))
  assert.deepEqual(found.slice(0, 5), [], `${found.length} settings are wrong`)
})

test('the product rule figure keeps its labels inside the picture and apart, at every setting', () => {
  // The three sliders on the Derivatives page: h 0.01..1.5, u' 0..2, v' 0..2.
  const viewBox: [number, number, number, number] = [-1.3, -0.5, 7.8, 6]
  const found: string[] = []
  for (const h of [0.01, ...steps(0.1, 1.5, 0.1)])
    for (const a of steps(0, 2, 0.25))
      for (const b of steps(0, 2, 0.25))
        found.push(...faults(productRuleLabels(h, a, b), viewBox, `h ${h}, u' ${a}, v' ${b}`))
  assert.deepEqual(found.slice(0, 5), [], `${found.length} settings are wrong`)
})
