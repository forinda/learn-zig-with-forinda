// This site's navigation and theme settings: what @clarusjs/theme-docs shows in the header, sidebar and footer.
import { pagesNav, type ThemeConfig } from '@clarusjs/theme-docs/nav.ts'
import pages from 'virtual:theme-docs/pages'
import { sidebar } from './sidebar.ts'

export const sections = pagesNav(sidebar, pages)

export const theme: ThemeConfig = {
  brand: { text: 'Zero to Hero', accent: ' in Zig', logo: '/logo.svg' },
  sections,
  menuLinks: sections.map((s) => ({ label: s.title, href: s.href })),
  // "Edit this page" under every Guide, project and Course page.
  editLink: 'https://github.com/forinda/learn-zig-with-forinda/edit/main/src/pages/:file',
  search: true,
  viewTransitions: true,
  // Lessons are the Course section's pages; progress (XP, quiz answers) stays in the browser.
  learn: { section: 'learn', progress: '/learn/progress' },
  pages,
  // The source on GitHub: every page, every step's code, and the issues.
  social: [{ label: 'GitHub', href: 'https://github.com/forinda/learn-zig-with-forinda', icon: 'github' }],
  // A step's files are 30 to 45 tabs: one row that scrolls sideways, instead of rows of tabs above the code.
  codeGroups: 'scroll',
  footer: 'Zero to Hero in Zig: learn Zig 0.17 by building a terminal racing game.',
}
