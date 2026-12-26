// Pictures made of letters, for the figures (as in gfx's ascii.zig and donut.zig).

/** How much of its cell each letter fills, in hundredths. */
const letters = [
  [' ', 0],
  ['.', 2],
  [':', 4],
  ['!', 8],
  ['c', 12],
  ['o', 16],
  ['O', 21],
  ['@', 26],
] as const

/** The letter that comes closest to this much light, from 0 to 1. */
export function letter(light: number) {
  let best: (typeof letters)[number] = letters[0]
  for (const some of letters) if (Math.abs(some[1] - light * 26) < Math.abs(best[1] - light * 26)) best = some
  return best[0]
}

const turned = (x: number, y: number, a: number) =>
  [x * Math.cos(a) - y * Math.sin(a), x * Math.sin(a) + y * Math.cos(a)] as const

/** A ring in the light, 48 by 23 letters, tipped forward and then turned like a wheel. */
export function donut(tip: number, spin: number) {
  const cells = Array.from({ length: 23 }, () => Array.from({ length: 48 }, () => ' '))
  const nearest = cells.map((line) => line.map(() => -100))
  const place = (x: number, y: number, z: number) => {
    const [up, near] = turned(y, z, tip)
    return [...turned(x, up, spin), near] as const
  }
  const long = Math.hypot(0.5, 0.7, 0.8)
  for (let i = 0; i < 180; i++)
    for (let j = 0; j < 60; j++) {
      const [round, small] = [(i * Math.PI) / 90, (j * Math.PI) / 30]
      const flat = [Math.cos(small) * Math.cos(round), Math.cos(small) * Math.sin(round), Math.sin(small)] as const
      const out = place(...flat)
      const at = place(flat[0] + 2 * Math.cos(round), flat[1] + 2 * Math.sin(round), flat[2])
      const scale = 46 / (7 - at[2])
      const column = Math.round(24 + scale * at[0])
      const line = Math.round(11 - (scale * at[1]) / 2)
      if (!cells[line]?.[column] || at[2] <= nearest[line]![column]!) continue
      nearest[line]![column] = at[2]
      const light = Math.max(0, (-0.5 * out[0] + 0.7 * out[1] + 0.8 * out[2]) / long)
      cells[line]![column] = letter(0.1 + 0.9 * light)
    }
  return cells.map((line) => line.join(''))
}
