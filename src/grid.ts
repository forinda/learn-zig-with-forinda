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
