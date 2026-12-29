// The header's sections and each one's sidebar groups, from src/groups.ts. Pages fill the groups:
// src/pages/<section>/**/*.md, frontmatter `group` and `order`. A section's link is its own index page: /guide,
// /projects, /maths, /ai and /learn each name their track and list what is in it, which is both a way in for a
// reader and the page a search engine can rank for the track as a whole.
import type { Section } from '@clarusjs/theme-docs/nav.ts'
import { accents, groups, sections, type SectionKey } from './groups.ts'

export const sidebar: Section[] = (Object.keys(sections) as SectionKey[]).map((key) => ({
  key,
  title: sections[key],
  // Every section's link goes to its own page, which names the track and lists what is in it, rather than to the
  // first step of the first part.
  href: '/' + key,
  // Projects, Maths and AI wear their own colour; the Guide and the Course keep the cobalt.
  accent: key in accents ? accents[key as keyof typeof accents] : undefined,
  groups: groups[key].map((g) => ({ ...g, items: [] })),
}))
