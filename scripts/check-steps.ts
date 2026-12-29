// Builds, tests and runs every lesson step with Zig 0.17: `node scripts/check-steps.ts [filter]` (CI runs it on
// Linux and Windows; the macOS leg is out while hosted arm64 runners never get a machine - .github/workflows/ci.yml).
// Running it checks the real terminal output path too: the program must exit cleanly and
// print something. One line per step, exit 1 when any fails. `filter` keeps steps whose name contains it (a
// project's steps are named with its folder: kv/01-log).
import { spawnSync } from 'node:child_process'
import { existsSync, readdirSync, statSync } from 'node:fs'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'

export const ZIG_VERSION = '0.17.0'
export const CODE = fileURLToPath(new URL('../code/', import.meta.url))
export const STEPS = join(CODE, 'steps')

/** Where steps live: the course's (code/steps, diffs in code/diffs) and each project's (code/projects/<name>/steps,
 * diffs in code/projects/<name>/diffs). `name` prefixes a project's steps in output ("kv/01-log").
 *
 * `diffs` is undefined for a track that keeps none. Every other track is one program growing a step at a time, so
 * the patch between two steps is the lesson; Contests is a body of technique, where each step is a different
 * algorithm and the patch from Dijkstra to Bellman-Ford is a rewrite rather than something to read. */
export type StepRoot = { name: string; steps: string; diffs?: string }

/** Tracks whose steps do not build on each other, so no diffs are written or checked for them. */
const NO_DIFFS = new Set(['contests'])

export function stepRoots(code = CODE): StepRoot[] {
  const projects = join(code, 'projects')
  const own = existsSync(projects) ? readdirSync(projects).filter((p) => existsSync(join(projects, p, 'steps'))).sort() : []
  return [
    { name: '', steps: join(code, 'steps'), diffs: join(code, 'diffs') },
    ...own.map((p) => ({
      name: `${p}/`,
      steps: join(projects, p, 'steps'),
      diffs: NO_DIFFS.has(p) ? undefined : join(projects, p, 'diffs'),
    })),
  ]
}

/** Step folders (NN-slug) under `dir`, sorted. */
export function listSteps(dir: string): string[] {
  if (!existsSync(dir)) return []
  return readdirSync(dir)
    .filter((name) => /^\d{2}-[a-z0-9-]+$/.test(name) && statSync(join(dir, name)).isDirectory())
    .sort()
}

/** Run `zig <args>` in `cwd`; null when it worked, else the first error line. `output`: stdout must not be empty. */
function zig(cwd: string, args: string[], output = false): string | null {
  const r = spawnSync('zig', args, { cwd, encoding: 'utf8', input: '' })
  if (r.error) return `zig not found: ${r.error.message}`
  if (r.status === 0) return output && !r.stdout.trim() ? `${args.join(' ')}: printed nothing` : null
  const out = `${r.stderr}\n${r.stdout}`
  return out.split('\n').find((l) => /error/i.test(l))?.trim() ?? `exit ${r.status}`
}

function main(): void {
  const version = spawnSync('zig', ['version'], { encoding: 'utf8' }).stdout?.trim()
  if (version !== ZIG_VERSION) {
    console.error(`Zig ${ZIG_VERSION} is required, found ${version ?? 'none'}`)
    process.exit(1)
  }
  const filter = process.argv[2] ?? ''
  let failed = 0
  for (const root of stepRoots()) {
    for (const step of listSteps(root.steps).filter((s) => (root.name + s).includes(filter))) {
      const dir = join(root.steps, step)
      const error = zig(dir, ['build']) ?? zig(dir, ['build', 'test']) ?? zig(dir, ['build', 'run'], true)
      console.log(error ? `FAIL ${root.name}${step}: ${error}` : `ok ${root.name}${step}`)
      if (error) failed++
    }
  }
  if (failed) process.exit(1)
}

if (process.argv[1] === fileURLToPath(import.meta.url)) main()
