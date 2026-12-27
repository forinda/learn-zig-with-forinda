/**
 * The measurements behind the drawings on LoRA.
 *
 * Printed by `zig build run -Doptimize=ReleaseFast -- adapters 4`, `-- lift 1500 4` and `-- obey` in
 * code/projects/ai/steps/42-lora, from the same step-25,000 checkpoint step 41 tuned.
 */

/** Every shape of grid in the model: what it holds, and what a rank-4 adapter for it would hold. */
export const shapes: { rows: number; cols: number; held: number; adapter: number; adapted: boolean }[] = [
  { rows: 2048, cols: 64, held: 131072, adapter: 8448, adapted: true },
  { rows: 64, cols: 8, held: 512, adapter: 288, adapted: true },
  { rows: 64, cols: 64, held: 4096, adapter: 512, adapted: true },
  { rows: 1, cols: 64, held: 64, adapter: 260, adapted: false },
  { rows: 64, cols: 256, held: 16384, adapter: 1280, adapted: true },
  { rows: 1, cols: 256, held: 256, adapter: 1028, adapted: false },
  { rows: 256, cols: 64, held: 16384, adapter: 1280, adapted: true },
  { rows: 64, cols: 2048, held: 131072, adapter: 8448, adapted: true },
]

/** The model, and what a rank-4 fitting of it comes to. */
export const counts = { model: 509888, adapters: 66816, grids: 153, adaptedGrids: 137 }

/** The rank the page measures at. */
export const rank = 4

/** Asked for each thing 50 times, the same seeds for all three models. */
export const things: { word: string; base: number; full: number; lora: number }[] = [
  { word: 'cat', base: 5, full: 10, lora: 8 },
  { word: 'dog', base: 5, full: 7, lora: 5 },
  { word: 'ball', base: 2, full: 8, lora: 6 },
  { word: 'tree', base: 1, full: 12, lora: 9 },
  { word: 'bird', base: 9, full: 8, lora: 12 },
  { word: 'box', base: 4, full: 8, lora: 10 },
  { word: 'cake', base: 1, full: 1, lora: 0 },
  { word: 'car', base: 4, full: 11, lora: 13 },
  { word: 'frog', base: 9, full: 10, lora: 5 },
  { word: 'bear', base: 8, full: 7, lora: 12 },
  { word: 'duck', base: 7, full: 5, lora: 4 },
  { word: 'fish', base: 5, full: 22, lora: 13 },
  { word: 'boat', base: 14, full: 14, lora: 12 },
  { word: 'star', base: 1, full: 2, lora: 4 },
  { word: 'hat', base: 0, full: 5, lora: 4 },
  { word: 'door', base: 2, full: 5, lora: 6 },
  { word: 'flower', base: 3, full: 2, lora: 5 },
  { word: 'apple', base: 0, full: 0, lora: 2 },
]

/** How many tries each thing got, for each model. */
export const tries = 50

/** The two LoRA runs, and the full fine-tune beside them. `obeyed` is over 900 tries. */
export const runs = [
  { name: 'the base model', numbers: 0, rate: 0, held: 2.4564, obeyed: 0.089 },
  { name: 'LoRA at the full fine-tune\u2019s rate', numbers: 66816, rate: 1e-4, held: 2.306, obeyed: 0.094 },
  { name: 'LoRA at ten times that rate', numbers: 66816, rate: 1e-3, held: 2.2688, obeyed: 0.144 },
  { name: 'the full fine-tune', numbers: 509888, rate: 1e-4, held: 2.2441, obeyed: 0.152 },
]

/** How often chance alone would give a difference this big, from the paired test. */
export const luck = {
  slowAgainstBase: 0.7382,
  fastAgainstBase: 0.0003,
  fastAgainstFull: 0.6533,
}
