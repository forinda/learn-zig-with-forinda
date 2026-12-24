// The site's sections and each one's sidebar groups, in order. src/sidebar.ts builds the sidebar from them;
// src/schemas.ts only accepts these titles in a page's `group`, so a typo fails the build. The Guide teaches and the
// Course checks understanding: both are grouped by the 13 parts, and the Projects after them have their own section
// (the Course has their lessons too, after the parts). The course is one section (`learn`) so the lesson
// layout numbers every lesson across it.
import type { GroupIcon } from '@clarusjs/theme-docs/nav.ts'

type G = readonly { title: string; icon: GroupIcon }[]

export const sections = {
  start: 'Start here',
  guide: 'Guide',
  projects: 'Projects',
  learn: 'Course',
} as const

export type SectionKey = keyof typeof sections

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
] as const

export const groups = {
  start: [{ title: 'Welcome', icon: 'rocket' }],
  guide: parts,
  projects,
  learn: [...parts, ...projects],
} as const satisfies Record<SectionKey, G>
