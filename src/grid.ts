/** The figures' grid: a path with a line at every multiple of `step`, for a picture with this viewBox. */
export function grid(x: number, y: number, width: number, height: number, step = 1) {
  let d = ''
  for (let i = Math.ceil(x / step); i * step <= x + width; i++) d += `M${i * step} ${y}v${height}`
  for (let i = Math.ceil(y / step); i * step <= y + height; i++) d += `M${x} ${i * step}h${width}`
  return d
}

/**
 * The numbers to write along one axis of a figure, from `from` to `to`, leaving out 0: the origin carries its own
 * label, and a 0 on both axes would print twice in the same place.
 *
 * A figure draws `y` upwards while SVG counts it downwards, so a caller placing the vertical ticks negates these.
 */
export function ticks(from: number, to: number, step = 1) {
  const out: number[] = []
  for (let i = Math.ceil(from / step); i * step <= to; i++) if (i !== 0) out.push(i * step)
  return out
}

/** The two axes of a figure, for a picture with this viewBox: the line y = 0 and the line x = 0. */
export function axes(x: number, y: number, width: number, height: number) {
  return `M${x} 0H${x + width}M0 ${y}V${y + height}`
}

/**
 * Where to write the numbers along a figure's two axes, given the values each axis should carry (`ticks` gives those)
 * and the font size they are drawn at.
 *
 * The offsets are multiples of that size, so a figure drawn in tens of units and one drawn in single units both get
 * numbers the same distance from the line, in their own units. They were measured on the Distance page until nothing
 * overlapped: the horizontal row sits far enough below the line to clear the vertical column's first number, and the
 * vertical column sits close enough to its own line to clear the horizontal row's.
 *
 * `y` counts downwards in SVG and upwards in the maths, so the vertical values are negated here.
 */
export function plane(across: number[], up: number[], size = 0.48) {
  return [
    ...across.map((n) => ({ x: n, y: size * 1.67, text: String(n), anchor: 'middle' })),
    ...up.map((n) => ({ x: -size * 0.3, y: -n + size * 0.35, text: String(n), anchor: 'end' })),
  ]
}
