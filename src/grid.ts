/** The figures' grid: a path with a line at every multiple of `step`, for a picture with this viewBox. */
export function grid(x: number, y: number, width: number, height: number, step = 1) {
  let d = ''
  for (let i = Math.ceil(x / step); i * step <= x + width; i++) d += `M${i * step} ${y}v${height}`
  for (let i = Math.ceil(y / step); i * step <= y + height; i++) d += `M${x} ${i * step}h${width}`
  return d
}
