import { organization, website } from 'clarusjs/seo'
import { defineConfig } from 'vite'
import clarusjs from 'clarusjs/vite'
import markdown from '@clarusjs/content'
import { clarusjsDevtools } from '@clarusjs/devtools'
import { themeDocs } from '@clarusjs/theme-docs/vite.js'
import temml from 'temml'
import texmath from 'markdown-it-texmath'
import { schemas } from './src/schemas.ts'

// The site is served from the root of tutme.forinda.org, so the base stays '/'. BASE can still override it.
export default defineConfig({
  base: process.env.BASE ?? '/',
  plugins: [
    // The sidebar from src/pages (frontmatter `group` + `order`), search, and llms.txt for AI tools.
    themeDocs({
      // The footer credits the course and names its licenses (README.md, License).
      components: { footer: '/src/parts/course-footer.tscl' },
      llms: {
        title: 'Tutme',
        summary:
          'Free education on the hard parts of computing, each one taught by building it from scratch and checking it with numbers. Zig 0.17 is the language throughout, learned on the way by building a terminal cycling race. Then: a Redis server, an interpreter, a CPU emulator and a kernel, version control, a key-value database, the maths behind graphics, and artificial intelligence from a first formula to a language model that writes stories.',
        site: 'https://tutme.forinda.org',
      },
    }),
    // Components in src/components, and layouts, are used by their kebab-case name, no @import needed (its default).
    clarusjs({
      // Moving between pages swaps the page instead of reloading it.
      fragments: true,
      // The site's address (the path comes from base): vite build writes sitemap.xml and robots.txt, and pages get
      // canonical URLs and social cards.
      site: { url: 'https://tutme.forinda.org', name: 'Tutme', image: '/og.png', lang: 'en-GB' },
      head: {
        titleTemplate: '%s · Tutme',
        // Who wrote the site, so a search engine can tie the domain to a person rather than guess.
        jsonLd: [
          website({ name: 'Tutme', url: 'https://tutme.forinda.org/' }),
          organization({
            name: 'Tutme',
            url: 'https://tutme.forinda.org/',
            logo: 'https://tutme.forinda.org/logo.svg',
            sameAs: ['https://github.com/forinda/tutme'],
          }),
        ],
        tags: [
          // The SVG for browsers that take it, the .ico for the rest, a full-bleed square for iOS home screens, and
          // the browser's bar in the page's own colour, light and dark.
          ['link', { rel: 'icon', href: '/logo.svg', type: 'image/svg+xml' }],
          ['link', { rel: 'icon', href: '/favicon.ico', sizes: '48x48' }],
          ['link', { rel: 'apple-touch-icon', href: '/apple-touch-icon.png' }],
          ['meta', { name: 'theme-color', content: '#f8fafe', media: '(prefers-color-scheme: light)' }],
          ['meta', { name: 'theme-color', content: '#0c1221', media: '(prefers-color-scheme: dark)' }],
          // The share card. The theme writes og:title, og:description, og:url and og:image for every page; these say
          // what the image is. LinkedIn in particular wants the size up front: without it, its first scrape of a new
          // link often renders the card with no picture at all, and it caches that for days. The file is one card for
          // the whole site (scripts/og.py renders it from the real build), 1200 x 630, under the 5 MB both LinkedIn
          // and X allow.
          ['meta', { property: 'og:image:width', content: '1200' }],
          ['meta', { property: 'og:image:height', content: '630' }],
          ['meta', { property: 'og:image:type', content: 'image/png' }],
          [
            'meta',
            {
              property: 'og:image:alt',
              content: 'Tutme: master software engineering, from scratch in Zig',
            },
          ],
          // X reads the og: tags for everything but the picture, which it wants under its own name.
          ['meta', { name: 'twitter:image', content: 'https://tutme.forinda.org/og.png' }],
          // ```mermaid blocks become diagrams in the browser (public/diagrams.js); output blocks that hold a compiler
          // error are marked as one (public/code-output.js).
          ['script', { type: 'module', src: '/diagrams.js' }],
          ['script', { type: 'module', src: '/code-output.js' }],
          // Google tag (gtag.js): Google Analytics.
          ['script', { async: true, src: 'https://www.googletagmanager.com/gtag/js?id=G-RV6YZYYD1F' }],
          [
            'script',
            {},
            "window.dataLayer = window.dataLayer || [];\nfunction gtag(){dataLayer.push(arguments);}\ngtag('js', new Date());\ngtag('config', 'G-RV6YZYYD1F');",
          ],
          // Google Tag Manager, for tags added without a deploy. Its <noscript> iframe is left out: it needs to sit
          // right after <body>, which the head takes no tags for, and it only covers browsers with no JavaScript.
          [
            'script',
            {},
            "(function(w,d,s,l,i){w[l]=w[l]||[];w[l].push({'gtm.start':new Date().getTime(),event:'gtm.js'});var f=d.getElementsByTagName(s)[0],j=d.createElement(s),dl=l!='dataLayer'?'&l='+l:'';j.async=true;j.src='https://www.googletagmanager.com/gtm.js?id='+i+dl;f.parentNode.insertBefore(j,f);})(window,document,'script','dataLayer','GTM-TPGQSGN7');",
          ],
        ],
      },
      // Markdown pages (src/pages/**/*.md), in the docs layout (lessons pick the lesson layout in frontmatter).
      sources: [
        markdown({
          layout: '/src/layouts/docs-layout.tscl',
          // ::: tip / ::: warning blocks and > [!NOTE] alerts.
          container: { tag: 'callout', from: '@clarusjs/theme-docs/callout.tscl' },
          // Line numbers on code blocks (not on shell commands: those are copied, not referred to by line).
          lineNumbers: true,
          // A copy button on every code block: readers copy the code into their own project.
          copy: { tag: 'copy', from: '@clarusjs/theme-docs/copy.tscl' },
          // ::: code-group blocks: several files (or versions) as tabs, so long pages stay short.
          codeGroups: { tag: 'code-tabs', from: '@clarusjs/theme-docs/code-tabs.tscl' },
          // ::: quiz blocks in lessons render through the theme's quiz (its options are an island).
          quiz: { tag: 'quiz', from: '@clarusjs/theme-docs/quiz.tscl' },
          // Formulas between $ and $$ become MathML when the site is built: no script in the browser
          // (tests/formulas.test.ts finds the ones that don't compile).
          use: [[texmath, { engine: temml }]],
          // Every page's frontmatter is checked (src/schemas.ts); lessons need their step, minutes and competency.
          schema: schemas,
        }),
      ],
    }),
    // vite dev only: a button on each page (Alt+Shift+D) with its components, islands, routes and diagnostics.
    clarusjsDevtools(),
  ],
})
