// Frontmatter rules for every page: markdown({ schema }) in vite.config.ts fails the build when one is broken.
import type { StandardSchema } from '@clarusjs/content'
import { groups } from './groups.ts'

type Issue = { message: string; path: string[] }
type Data = Record<string, unknown>

const text = (d: Data, key: string, issues: Issue[]) => {
  if (typeof d[key] !== 'string' || !(d[key] as string).trim())
    issues.push({ message: 'Expected a non-empty string', path: [key] })
}

function schema(vendorRules: (d: Data, issues: Issue[]) => void): StandardSchema<Data> {
  return {
    '~standard': {
      version: 1,
      vendor: 'forinda-zig-learn',
      validate(value) {
        const d = (value ?? {}) as Data
        const issues: Issue[] = []
        vendorRules(d, issues)
        return issues.length ? { issues } : { value: d }
      },
    },
  }
}

/**
 * A search result shows about 160 characters, so the first sentence should stand alone by then. This only stops the
 * ones that run away: 76 pages sit between 160 and 200 and read well enough cut off, and the 23 that were over 200
 * were rewritten rather than left to the check.
 */
const longest = 200

const page = (allowed: readonly string[]) => (d: Data, issues: Issue[]) => {
  text(d, 'title', issues)
  text(d, 'description', issues)
  if (typeof d.description === 'string' && d.description.length > longest)
    issues.push({ message: `${d.description.length} characters: keep it under ${longest}`, path: ['description'] })
  if (!allowed.includes(d.group as string))
    issues.push({ message: `Expected one of: ${allowed.join(', ')}`, path: ['group'] })
  if (!Number.isInteger(d.order)) issues.push({ message: 'Expected a whole number', path: ['order'] })
}

const startPage = page(groups.start.map((g) => g.title))
const coursePage = page(groups.learn.map((g) => g.title))
const stepName = (d: Data, issues: Issue[]) => {
  if (typeof d.step !== 'string' || !/^\d{2}-[a-z0-9-]+$/.test(d.step))
    issues.push({ message: 'Expected a step folder name like 01-hello', path: ['step'] })
}

/** A guide page: teaching, in the docs layout, paired with a code step. */
const guidePage = (d: Data, issues: Issue[]) => {
  page(groups.guide.map((g) => g.title))(d, issues)
  stepName(d, issues)
}

/**
 * A notes page: a retrospective across a whole stage. It names no code step and has no lesson, and it carries no
 * `group`, because the theme pairs every grouped page with a lesson at the same path under `learn/`. It is linked
 * from the pages it draws on instead. `tests/rules.ts` leaves `notes.md` out of the page checks for the same
 * reason it leaves out `index.md` — neither is a step.
 */
const notesPage = (d: Data, issues: Issue[]) => {
  text(d, 'title', issues)
  text(d, 'description', issues)
  if (d.sidebar !== 'false')
    issues.push({ message: 'Expected "false": a notes page is not a step in the sidebar', path: ['sidebar'] })
}

/** A project page: like a guide page, in the Projects section, paired with a step of its project. */
const projectPage = (d: Data, issues: Issue[]) => {
  page(groups.projects.map((g) => g.title))(d, issues)
  stepName(d, issues)
}

/** A Maths for graphics page: like a project page, in its own section. */
const mathsPage = (d: Data, issues: Issue[]) => {
  page(groups.maths.map((g) => g.title))(d, issues)
  stepName(d, issues)
}

/** An AI from scratch page: the same, in its section. */
const aiPage = (d: Data, issues: Issue[]) => {
  page(groups.ai.map((g) => g.title))(d, issues)
  stepName(d, issues)
}

/**
 * A Contests page: like a maths or AI page, plus the level it asks of the reader.
 *
 * The level is a promise about effort, and it is what makes a second route through the track possible: every stage
 * has at least one warm-up, so reading the warm-up of all ten meets every subject for a tenth of the work. A page
 * that forgot to say would quietly drop out of that route, so the build refuses it.
 */
export const LEVELS = ['warm-up', 'standard', 'hard'] as const

const contestsPage = (d: Data, issues: Issue[]) => {
  page(groups.contests.map((g) => g.title))(d, issues)
  stepName(d, issues)
  if (!LEVELS.includes(d.level as (typeof LEVELS)[number]))
    issues.push({ message: `Expected one of: ${LEVELS.join(', ')}`, path: ['level'] })
}

/** A stage's practice page: paired with that stage's practice step, and carrying no level of its own, because the
 * problems on it set their own and span the three. */
const contestsPractice = (d: Data, issues: Issue[]) => {
  page(groups.contests.map((g) => g.title))(d, issues)
  stepName(d, issues)
}

/** The Course's own page: a listing, not a lesson, so it has no group, order or step. */
const coursePick = (d: Data, issues: Issue[]) => {
  text(d, 'title', issues)
  text(d, 'description', issues)
  if (typeof d.description === 'string' && d.description.length > longest)
    issues.push({ message: `${d.description.length} characters: keep it under ${longest}`, path: ['description'] })
  // `sidebar` is the key the theme reads (vite.js compares it to the string 'false'). An earlier version of this
  // check asked for `hidden: true`, which the theme ignores: the page then appeared in a group of its own at the
  // end of the sidebar, and opening the track scrolled the sidebar to the bottom.
  if (d.sidebar !== 'false')
    issues.push({ message: 'Expected "false": the header links it, so it is not a sidebar entry', path: ['sidebar'] })
}

/** A lesson: checks understanding, in the lesson layout, one `##` step at a time, paired with a code step. */
const lesson = (d: Data, issues: Issue[]) => {
  coursePage(d, issues)
  if (d.layout !== '/src/layouts/lesson-layout.tscl')
    issues.push({ message: 'Expected /src/layouts/lesson-layout.tscl', path: ['layout'] })
  if (d.steps !== true) issues.push({ message: 'Expected true', path: ['steps'] })
  if (!Number.isInteger(d.minutes) || (d.minutes as number) <= 0)
    issues.push({ message: 'Expected a positive whole number', path: ['minutes'] })
  stepName(d, issues)
  text(d, 'competency', issues)
}

/** One schema per folder, keyed by the glob vite.config.ts applies it to (the first match wins). */
export const schemas = {
  // A track's own page comes before its steps: the first match wins, and an index is a listing, not a step.
  'guide/index.md': schema(coursePick),
  'projects/index.md': schema(coursePick),
  'maths/index.md': schema(coursePick),
  'ai/index.md': schema(coursePick),
  'contests/index.md': schema(coursePick),
  'guide/**/*.md': schema(guidePage),
  'projects/**/index.md': schema(coursePick), // a track's own hub, before its steps: the first match wins
  'projects/**/*.md': schema(projectPage),
  'maths/**/*.md': schema(mathsPage),
  'ai/**/notes.md': schema(notesPage), // before the steps: the first match wins
  'ai/**/*.md': schema(aiPage),
  'contests/**/practice.md': schema(contestsPractice), // before the steps: the first match wins
  'contests/**/*.md': schema(contestsPage),
  'learn/index.md': schema(coursePick), // before the lessons: the first match wins
  'learn/**/*.md': schema(lesson),
  'start/**/*.md': schema(startPage),
  'index.md': schema(startPage),
}
