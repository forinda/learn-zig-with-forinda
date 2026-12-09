import { defineConfig } from 'vite'
import clarusjs from 'clarusjs/vite'
import markdown from '@clarusjs/content'
import { themeDocs } from '@clarusjs/theme-docs/vite.js'
import { schemas } from './src/schemas.ts'

// GitHub Pages serves the site under /learn-zig-with-forinda/ (BASE in the deploy workflow); locally it's at /.
export default defineConfig({
  base: process.env.BASE ?? '/',
  plugins: [
    // The sidebar from src/pages (frontmatter `group` + `order`), search, and llms.txt for AI tools.
    themeDocs({
      // The footer credits the course and names its licenses (README.md, License).
      components: { footer: '/src/parts/footer.tscl' },
      llms: {
        title: 'Zero to Hero in Zig',
        summary: 'A course from zero programming to confident Zig 0.17, building a terminal cycling race: basics, memory, data structures, simulation, AI, file I/O, the build system, C libraries and networking.',
        site: 'https://forinda.github.io/learn-zig-with-forinda',
      },
    }),
    clarusjs({
      // Moving between pages swaps the page instead of reloading it.
      fragments: true,
      // The site's address (the path comes from base): vite build writes sitemap.xml and robots.txt, and pages get
      // canonical URLs and social cards.
      site: { url: 'https://forinda.github.io', name: 'Zero to Hero in Zig', image: '/og.png' },
      head: {
        titleTemplate: '%s · Zero to Hero in Zig',
        tags: [
          // The SVG for browsers that take it, the .ico for the rest, a full-bleed square for iOS home screens, and
          // the browser's bar in Agama's cobalt (the mark's tile). One colour for both modes: clarusjs keeps one
          // <meta name="theme-color"> per name, whatever its media, so a light and a dark one can't both be sent:
          // https://github.com/forinda/clarusjs/issues/1188
          ['link', { rel: 'icon', href: '/logo.svg', type: 'image/svg+xml' }],
          ['link', { rel: 'icon', href: '/favicon.ico', sizes: '48x48' }],
          ['link', { rel: 'apple-touch-icon', href: '/apple-touch-icon.png' }],
          ['meta', { name: 'theme-color', content: '#2f6fe0' }],
          // ```mermaid blocks become diagrams in the browser (public/diagrams.js); output blocks that hold a compiler
          // error are marked as one (public/code-output.js).
          ['script', { type: 'module', src: '/diagrams.js' }],
          ['script', { type: 'module', src: '/code-output.js' }],
          // Google tag (gtag.js): Google Analytics.
          ['script', { async: true, src: 'https://www.googletagmanager.com/gtag/js?id=G-RV6YZYYD1F' }],
          ['script', {}, "window.dataLayer = window.dataLayer || [];\nfunction gtag(){dataLayer.push(arguments);}\ngtag('js', new Date());\ngtag('config', 'G-RV6YZYYD1F');"],
        ],
      },
      // Markdown pages (src/pages/**/*.md), in the docs layout (lessons pick the lesson layout in frontmatter).
      sources: [markdown({
        layout: '/src/layouts/docs.tscl',
        // Components in src/components are used by tag in Markdown, no @import needed.
        components: ['/src/components'],
        // ::: tip / ::: warning blocks and > [!NOTE] alerts.
        container: { tag: 'callout', from: '@clarusjs/theme-docs/callout.tscl' },
        // Line numbers on code blocks (not on shell commands: those are copied, not referred to by line).
        lineNumbers: true,
        // A copy button on every code block: readers copy the code into their own project.
        copy: { tag: 'copy', from: '@clarusjs/theme-docs/copy.tscl' },
        // ::: code-group blocks: several files (or versions) as tabs, so long pages stay short.
        codeGroups: { tag: 'codeTabs', from: '@clarusjs/theme-docs/code-tabs.tscl' },
        // ::: quiz blocks in lessons render through the theme's quiz (its options are an island).
        quiz: { tag: 'quiz', from: '@clarusjs/theme-docs/quiz.tscl' },
        // Every page's frontmatter is checked (src/schemas.ts); lessons need their step, minutes and competency.
        schema: schemas,
      })],
    }),
  ],
})
