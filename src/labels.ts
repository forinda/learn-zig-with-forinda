/**
 * Where the words on an interactive figure sit, and whether they fit.
 *
 * The figures' labels move with their sliders, so a placement that looks right in the default view can put a label
 * outside the picture or on top of another one at a setting nobody opens. Keeping the arithmetic here, out of the
 * templates, lets `tests/labels.test.ts` sweep every setting without a browser.
 */

/** One piece of text on a figure. `y` is its baseline, as SVG counts it, and `size` is its font size. */
export type Label = {
  x: number
  y: number
  text: string
  size: number
  anchor?: 'start' | 'middle' | 'end'
  /** Set on a label that names a part rather than pointing at one, so it is drawn back like an axis number. */
  muted?: boolean
}

export type Box = { left: number; right: number; top: number; bottom: number }

/**
 * The width of one character, as a share of the font size, and the height of a line.
 *
 * Measured in the browser on the figures' own font, taking the widest of each: a character came to 0.605 of the
 * font size, a line to 1.31, and the baseline sat 0.996 below the top of the box. Rounding these up any further
 * calls a label that deliberately sits against the edge of the picture a fault - the `u` on the product rule is
 * placed 0.005 inside the top - so the check uses the measurements as they are.
 */
const PER_CHARACTER = 0.605
const LINE_HEIGHT = 1.31
const ABOVE_BASELINE = 0.996

/** The rectangle a label covers, in the figure's own units. */
export function labelBox(label: Label): Box {
  const width = label.text.length * PER_CHARACTER * label.size
  const anchor = label.anchor ?? 'start'
  const left = anchor === 'middle' ? label.x - width / 2 : anchor === 'end' ? label.x - width : label.x
  const top = label.y - ABOVE_BASELINE * label.size
  return { left, right: left + width, top, bottom: top + LINE_HEIGHT * label.size }
}

/** Whether a box is wholly inside a viewBox, given as its four numbers. */
export function insideViewBox(box: Box, [x, y, width, height]: [number, number, number, number]): boolean {
  return box.left >= x && box.right <= x + width && box.top >= y && box.bottom <= y + height
}

/** Whether two boxes share any area. */
export function boxesHit(a: Box, b: Box): boolean {
  return a.left < b.right && b.left < a.right && a.top < b.bottom && b.top < a.bottom
}

/**
 * The two names on the Dot product page's shadow figure, for an arrow `across` and `up` with the line at `facing`
 * degrees.
 *
 * Each rides the middle of the line it names - an end can reach the edge of the picture, a middle cannot - and each
 * is pushed off that line at a right angle, the two in opposite directions. The direction comes from where the
 * middles already lie, so the labels always move apart: a fixed pair of directions pushed them together whenever
 * the arrow hung below its own shadow.
 */
export function shadowLabels(across: number, up: number, facing: number): Label[] {
  const dx = Math.cos((facing * Math.PI) / 180)
  const dy = Math.sin((facing * Math.PI) / 180)
  const d = across * dx + up * dy
  const dot = Math.abs(d) < 0.005 ? 0 : d
  const apart = (across / 2 - (dot * dx) / 2) * dy + (-up / 2 + (dot * dy) / 2) * dx
  // 1 unit, not the 0.8 this started at: when the two middles are the same point the labels are 2 apart, and
  // "the arrow" and "the shadow" side by side come to 1.73 of the figure's units between their centres.
  const perp = apart < 0 ? -1 : 1
  return [
    { x: across / 2 + perp * dy, y: -up / 2 + perp * dx + 0.1, text: 'the arrow', size: 0.3, anchor: 'middle' },
    { x: (dot * dx) / 2 - perp * dy, y: (-dot * dy) / 2 - perp * dx + 0.1, text: 'the shadow', size: 0.3, anchor: 'middle' },
  ]
}

/**
 * The four names on the Derivatives page's product rule figure, for a step `h` with slopes `a` and `b`.
 *
 * Each rides the middle of the shape it names, which is always inside the picture; the corner's sits under it and
 * is held off the bottom edge. Beside the corner it ran out of the viewBox once u' = 2 met h = 1.5. The strips
 * vanish as `h` goes to nothing, and a label for a shape too small to see is left out.
 */
export function productRuleLabels(h: number, a: number, b: number): Label[] {
  const labels: Label[] = [
    { x: 1.5, y: -0.16, text: 'u', size: 0.34, anchor: 'middle' },
    { x: -0.16, y: 1.1, text: 'v', size: 0.34, anchor: 'end' },
  ]
  if (a * h > 0.15) labels.push({ x: 3 + (a * h) / 2, y: -0.16, text: 'u\u2019h', size: 0.34, anchor: 'middle' })
  if (b * h > 0.15) labels.push({ x: -0.16, y: 2 + (b * h) / 2 + 0.12, text: 'v\u2019h', size: 0.34, anchor: 'end' })
  if (a * h > 0.15 && b * h > 0.15)
    labels.push({
      x: 3 + (a * h) / 2,
      y: Math.min(2 + b * h + 0.4, 5.3),
      text: 'the corner',
      size: 0.3,
      anchor: 'middle',
      muted: true,
    })
  return labels
}
