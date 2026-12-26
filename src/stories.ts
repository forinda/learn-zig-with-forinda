// What ai's step 35 measured on the TinyStories data, and the same cleaning in the browser.
/** Each odd character, what it becomes, and what to call it. */
export const swaps: [string, string, string][] = [
  ['\u2018', "'", 'left single quote'],
  ['\u2019', "'", 'right single quote'],
  ['\u201C', '"', 'left double quote'],
  ['\u201D', '"', 'right double quote'],
  ['\u2013', '-', 'en dash'],
  ['\u2014', '-', 'em dash'],
  ['\u2026', '...', 'three dots'],
  ['\u00A0', ' ', "a space that doesn't break"],
  ['\u200A', ' ', 'a hair-thin space'],
]
const table = new Map(swaps.map(([from, to]) => [from, to]))

/** Plain text: known characters are swapped, anything else above 127 is dropped. */
export function clean(text: string): { out: string; swapped: number; dropped: number } {
  let out = ''
  let swapped = 0
  let dropped = 0
  for (const letter of text) {
    const known = table.get(letter)
    if (known !== undefined) {
      out += known
      swapped++
    } else if (letter.codePointAt(0)! < 128) out += letter
    else dropped++
  }
  return { out, swapped, dropped }
}

/** How many bytes a piece holds, measured on the held-out stories, for vocabularies of 256 to 16,384. */
export const sizes = [
  { size: 256, bytes: 1.0, pieces: ['a', 'n', 'd'] },
  { size: 512, bytes: 2.37, pieces: ['You', ' fun', ' cl'] },
  { size: 1024, bytes: 3.22, pieces: ['so', ' listen', ' "L'] },
  { size: 2048, bytes: 3.92, pieces: [' wrong.', ' today', ' strange'] },
  { size: 4096, bytes: 4.44, pieces: [' embarrassed', " doesn't", ' repair'] },
  { size: 8192, bytes: 4.81, pieces: [' unicorn', ' guessed', ' kicking'] },
  { size: 16384, bytes: 5.0, pieces: ['arett', ' tricky.', ' costume,'] },
]

/** What share of all 377 million words the commonest 1, 2, 4, … of the 283,372 different ones make up. */
export const covers = [
  0.0472, 0.0913, 0.1548, 0.2136, 0.2817, 0.3655, 0.4686, 0.5709, 0.6658, 0.7502, 0.8259, 0.8867, 0.9354, 0.97, 0.9874,
  0.9951, 0.9982, 0.9994, 0.9999, 1,
]
