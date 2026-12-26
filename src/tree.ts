import type { Row } from '~/moons.ts'

export type Tree = {
  share: number
  count: number
  question?: { input: 'x' | 'y'; edge: number; below: Tree; above: Tree }
}

/** How mixed a group is: 0 if all rows are the same, 0.5 if it's half and half. */
export const mixed = (yes: number, count: number) => (count ? (2 * yes * (count - yes)) / count ** 2 : 0)

const count = (rows: readonly Row[]) => rows.filter((row) => row.yes).length

/** How mixed the two groups are, on average, if you cut at `edge`. */
export function after(rows: readonly Row[], input: 'x' | 'y', edge: number): number {
  const [below, above] = [rows.filter((row) => row[input] < edge), rows.filter((row) => row[input] >= edge)]
  return (
    (below.length * mixed(count(below), below.length) + above.length * mixed(count(above), above.length)) / rows.length
  )
}

/** The question that leaves the least mixed groups. */
export function best(
  rows: readonly Row[],
  inputs: readonly ('x' | 'y')[],
): { input: 'x' | 'y'; edge: number; left: number } | undefined {
  let found: { input: 'x' | 'y'; edge: number; left: number } | undefined
  const all = count(rows)
  for (const input of inputs) {
    const sorted = [...rows].sort((a, b) => a[input] - b[input])
    let yes = 0
    for (let k = 1; k < sorted.length; k++) {
      const [a, b] = [sorted[k - 1]!, sorted[k]!]
      if (a.yes) yes++
      if (a[input] === b[input]) continue
      const left = (k * mixed(yes, k) + (rows.length - k) * mixed(all - yes, rows.length - k)) / rows.length
      if (!found || left < found.left) found = { input, edge: (a[input] + b[input]) / 2, left }
    }
  }
  return found
}

/** Grows until every group is pure or `depth` questions deep. With `draw`, each question looks at one input, drawn by chance. */
export function grow(rows: readonly Row[], depth: number, draw?: () => number): Tree {
  const yes = count(rows)
  const tree: Tree = { share: yes / rows.length, count: rows.length }
  if (!depth || !yes || yes === rows.length) return tree
  const question = best(rows, draw ? [draw() < 0.5 ? 'x' : 'y'] : ['x', 'y'])
  if (question) {
    const { input, edge } = question
    const [below, above] = [rows.filter((row) => row[input] < edge), rows.filter((row) => row[input] >= edge)]
    tree.question = { input, edge, below: grow(below, depth - 1, draw), above: grow(above, depth - 1, draw) }
  }
  return tree
}

export function ask(tree: Tree, x: number, y: number): number {
  let at = tree
  while (at.question)
    at = (at.question.input === 'x' ? x : y) < at.question.edge ? at.question.below : at.question.above
  return at.share
}

export const leaves = (tree: Tree): number =>
  tree.question ? leaves(tree.question.below) + leaves(tree.question.above) : 1

/** Each tree learns from its own draw of the rows. */
export const forest = (rows: readonly Row[], count: number, draw: () => number): Tree[] =>
  Array.from({ length: count }, () =>
    grow(
      rows.map(() => rows[Math.floor(draw() * rows.length)]!),
      100,
      draw,
    ),
  )

export const vote = (trees: readonly Tree[], x: number, y: number) =>
  trees.reduce((sum, tree) => sum + ask(tree, x, y), 0) / trees.length

export const right = (trees: readonly Tree[], rows: readonly Row[]) =>
  rows.filter((row) => vote(trees, row.x, row.y) > 0.5 === row.yes).length / rows.length

/** The places where the trees say yes, as the path of an SVG: from -2.4 to 2.4, and from -1.6 to 1.6. */
export function map(trees: readonly Tree[], cell = 0.05): string {
  let out = ''
  for (let j = 0; j < 3.2 / cell - 0.5; j++) {
    const y = j * cell - 1.6
    let start = -1
    for (let i = 0; i <= Math.round(4.8 / cell); i++) {
      const yes = i < Math.round(4.8 / cell) && vote(trees, (i + 0.5) * cell - 2.4, -y - cell / 2) > 0.5
      if (yes && start < 0) start = i
      if (!yes && start >= 0) {
        const wide = ((i - start) * cell).toFixed(2)
        out += 'M' + (start * cell - 2.4).toFixed(2) + ' ' + y.toFixed(2) + 'h' + wide + 'v' + cell + 'h-' + wide + 'z'
        start = -1
      }
    }
  }
  return out
}
