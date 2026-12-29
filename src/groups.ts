// The site's sections and each one's sidebar groups, in order. src/sidebar.ts builds the sidebar from them;
// src/schemas.ts only accepts these titles in a page's `group`, so a typo fails the build.
//
// `start` is deliberately not a section: the Guide's first part already installs Zig and says hello, so a "Start here"
// beside "Guide" (whose own part 1 is called Start) gave a newcomer three places to begin. The pages under
// src/pages/start still build and keep their URLs; the home page carries what they say, and the footer links them. The Guide teaches and the
// Course checks understanding: both are grouped by the 13 parts, and the Projects after them have their own section
// (the Course has their lessons too, after the parts). Maths for graphics and AI from scratch stand beside the course, in
// stages. The course is one section (`learn`) so the lesson layout numbers every lesson across it.
import type { GroupIcon } from '@clarusjs/theme-docs/nav.ts'

type G = readonly { title: string; icon: GroupIcon }[]

export const sections = {
  guide: 'Guide',
  projects: 'Projects',
  maths: 'Maths', // short, like `ai`: the sidebar's switch gives each section an equal slice of 300 px
  ai: 'AI', // short: the header holds all six on a tablet
  contests: 'Contests',
  learn: 'Course',
} as const

export type SectionKey = keyof typeof sections

/**
 * The accent a section's pages wear, light and dark. theme-docs puts it on `<body>` as `--td-accent`, with a soft
 * tint mixed from it, and src/styles/docs.css derives its own `--accent` from that, so a section's colour reaches
 * the figures and callouts as well as the theme's chrome.
 *
 * Only Projects, Maths and AI have one. The Guide keeps the cobalt because the terminal racing game is its subject
 * and the cobalt is the lizard; the Course keeps it because it spans every section and should not wear one
 * section's colour; the home page has no section at all.
 *
 * Lightness is tuned per hue rather than held fixed - hue alone does not keep contrast, and a teal at the cobalt's
 * own lightness falls to 4.4 on --surface. tests/contrast.test.ts recomputes every one of these against the
 * stylesheet's neutrals, so a colour that drops under 4.5 fails the build rather than shipping.
 */
export const accents = {
  projects: { light: 'oklch(0.5 0.15 150)', dark: 'oklch(0.78 0.11 150)' },
  maths: { light: 'oklch(0.49 0.13 195)', dark: 'oklch(0.78 0.11 195)' },
  ai: { light: 'oklch(0.5 0.19 300)', dark: 'oklch(0.78 0.12 300)' },
  contests: { light: 'oklch(0.5 0.17 350)', dark: 'oklch(0.8 0.11 350)' },
} as const satisfies Partial<Record<SectionKey, { light: string; dark: string }>>

/** The 13 parts, in order (the Guide's and the Course's groups). */
const parts = [
  { title: 'Start', icon: 'rocket' },
  { title: 'Basics', icon: 'book' },
  { title: 'Structure', icon: 'layers' },
  { title: 'Memory', icon: 'box' },
  { title: 'Data structures and algorithms', icon: 'grid' },
  { title: 'A terminal game', icon: 'terminal' },
  { title: 'Chance and computer riders', icon: 'sparkles' },
  { title: 'File I/O', icon: 'file' },
  { title: 'The build system', icon: 'wrench' },
  { title: 'C libraries', icon: 'code' },
  { title: 'Networking', icon: 'message' },
  { title: 'Socket.IO and a web server', icon: 'panel' },
  { title: 'Shipping', icon: 'download' },
] as const

/** The projects after the parts, in order (the Projects section's groups, and the Course's after the parts). */
const projects = [
  { title: 'A key-value database', icon: 'box' },
  { title: 'A Redis-compatible server', icon: 'message' },
  { title: 'An interpreter', icon: 'code' },
  { title: 'Version control', icon: 'layers' },
  { title: 'An emulator and a kernel', icon: 'terminal' },
  { title: 'A neural network', icon: 'sparkles' },
  { title: 'Protocols from scratch', icon: 'panel' },
] as const

/** The stages of Maths for graphics, in order (its section's groups, and the Course's after the projects). */
const maths = [
  { title: 'Angles', icon: 'image' },
  { title: 'Vectors', icon: 'pointer' },
  { title: 'Transforms', icon: 'layers' },
  { title: 'Motion', icon: 'rocket' },
  { title: 'Colour', icon: 'sparkles' },
  { title: 'Drawing', icon: 'grid' },
  { title: 'Pixel art', icon: 'box' },
  { title: 'Image processing', icon: 'image' },
  { title: 'Terminal', icon: 'terminal' },
] as const

/** The stages of AI from scratch, in order (its section's groups, and the Course's after the maths). */
const ai = [
  { title: 'Maths for AI', icon: 'book' },
  { title: 'Statistics', icon: 'sparkles' },
  { title: 'Learning from data', icon: 'layers' },
  { title: 'Deeper networks', icon: 'grid' },
  { title: 'Images', icon: 'image' },
  { title: 'Words', icon: 'message' },
  { title: 'Attention', icon: 'sparkles' },
  { title: 'Stories', icon: 'book' },
  { title: 'Assistant', icon: 'message' },
  { title: 'Engineer', icon: 'panel' },
] as const

/** The stages of Contests, in order (its section's groups, and the Course's after the AI stages). */
const contests = [
  { title: 'Problems and budgets', icon: 'chart' },
  { title: 'Disjoint sets', icon: 'layers' },
  { title: 'Range queries', icon: 'table' },
  { title: 'Shortest paths', icon: 'pointer' },
  { title: 'Flows and matching', icon: 'form' },
  { title: 'Dynamic programming', icon: 'grid' },
  { title: 'Numbers', icon: 'book' },
  { title: 'Strings', icon: 'message' },
  { title: 'Geometry', icon: 'image' },
  { title: 'Greedy and games', icon: 'sparkles' },
] as const

export const groups = {
  start: [{ title: 'Welcome', icon: 'rocket' }],
  guide: parts,
  projects,
  maths,
  ai,
  contests,
  learn: [...parts, ...projects, ...maths, ...ai, ...contests],
} as const satisfies Record<SectionKey | 'start', G>
