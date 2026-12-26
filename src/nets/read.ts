import { make, type Grid } from '~/graph.ts'

/** Trained weights from their text: for each grid the size of a step (4 bytes), and then a signed byte for each weight. */
export function read(text: string, sizes: readonly (readonly [number, number])[]): Grid[] {
  const bytes = Uint8Array.from(atob(text), (c) => c.charCodeAt(0))
  const view = new DataView(bytes.buffer)
  let at = 0
  return sizes.map(([rows, cols]) => {
    const step = view.getFloat32(at, true)
    at += 4 + rows * cols
    const from = at - rows * cols
    return make(rows, cols, (i) => step * view.getInt8(from + i))
  })
}
