import { chance } from '~/chance.ts'

export type Row = { x: number; y: number; yes: boolean }

/** Made-up rows: two half circles that reach into each other. They come in turns, a yes and then a no. */
export function moons(seed: number, count: number, spread = 0.3): Row[] {
  const draw = chance(seed)
  const normal = () => Math.sqrt(-2 * Math.log(1 - draw())) * Math.cos(2 * Math.PI * draw())
  return Array.from({ length: count }, (_, i) => {
    const yes = i % 2 === 0
    const angle = Math.PI * draw()
    const [x, y] = yes ? [Math.cos(angle) - 0.5, Math.sin(angle) - 0.25] : [0.5 - Math.cos(angle), 0.25 - Math.sin(angle)]
    return { x: x + spread * normal(), y: y + spread * normal(), yes }
  })
}

/** The `k` rows closest to a place, the closest first. */
export function nearest(rows: readonly Row[], k: number, x: number, y: number): Row[] {
  const away = (row: Row) => (row.x - x) ** 2 + (row.y - y) ** 2
  return [...rows].sort((a, b) => away(a) - away(b)).slice(0, k)
}

/** Do most of the `k` closest rows say yes? */
export function vote(rows: readonly Row[], k: number, x: number, y: number): boolean {
  return nearest(rows, k, x, y).filter((row) => row.yes).length * 2 > Math.min(k, rows.length)
}

/** The share of right answers for the rows in `asked`. */
export function right(rows: readonly Row[], k: number, asked: readonly Row[]): number {
  return asked.filter((row) => vote(rows, k, row.x, row.y) === row.yes).length / asked.length
}
