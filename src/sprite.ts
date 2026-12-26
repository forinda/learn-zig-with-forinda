/** Little pictures written as text, for the pixel art figures (as in gfx's sprite.zig and rider.zig). */
export const colors: Record<string, string> = {
  k: '#23262f',
  o: '#f8682f',
  r: '#d23c32',
  s: '#e8b48c',
  b: '#2f6fe0',
  w: '#f5f3ea',
  g: '#8c93a3',
}

export const rider = [
  '........ooo.......',
  '.......ooooo......',
  '.......osss.......',
  '.....bbb.s........',
  '....bbbbbb........',
  '....bwwbbssss.....',
  '....bbbb....s.....',
  '....kkk.....kk....',
  '....kkkrrrrrr.....',
  '..kkkskr...rkkkk..',
  '.k...rss..rrk...k.',
  'k...r..rsr.k.r...k',
  'k..grrrrrs.k..g..k',
  'k......kkk.k.....k',
  '.k...k......k...k.',
  '..kkk........kkk..',
]

/** A bird that flaps its wings: the wing up, along, and down (as in gfx's bird.zig). */
export const bird = [
  [
    '................',
    '..gg............',
    '..ggg...........',
    '...ggg..........',
    '...gggg.........',
    '....gggg........',
    '....gggg.bbb....',
    'b...bgggbbkboo..',
    'bbbbbbbbbbbbo...',
    '.bbbbwwwwbbb....',
    '....wwwww.......',
    '................',
    '................',
    '................',
    '................',
    '................',
  ],
  [
    '................',
    '................',
    '................',
    '................',
    '................',
    '................',
    '.ggg.....bbb....',
    'b.ggggggbbkboo..',
    'bbbbggggbbbbo...',
    '.bbbbwwwwbbb....',
    '....wwwww.......',
    '................',
    '................',
    '................',
    '................',
    '................',
  ],
  [
    '................',
    '................',
    '................',
    '................',
    '................',
    '................',
    '.........bbb....',
    'b...bbbbbbkboo..',
    'bbbbbgggbbbbo...',
    '.bbbggggwbbb....',
    '....ggggw.......',
    '...gggg.........',
    '...ggg..........',
    '..ggg...........',
    '..gg............',
    '................',
  ],
]

/** One SVG path for each colour: a square for each of its pixels, with the top left one at `x`, `y`. */
export const paths = (rows: readonly string[], x = 0, y = 0): { mark: string; color: string; d: string }[] =>
  Object.entries(colors).map(([mark, color]) => ({
    mark,
    color,
    d: rows
      .flatMap((row, j) => [...row].map((c, i) => (c === mark ? `M${x + i} ${y + j}h1v1h-1z` : '')))
      .join(''),
  }))
