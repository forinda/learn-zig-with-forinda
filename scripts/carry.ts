// Carry a fix forward: `node scripts/carry.ts <fromStep> <patch>` applies the patch (paths like src/main.zig,
// as code/diffs has them) to every step after `fromStep`, then builds and tests those steps. It stops at the
// first step the patch doesn't apply to and names it: that step needs the fix by hand.
import { spawnSync } from 'node:child_process'
import { resolve, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { listSteps, STEPS } from './check-steps.ts'

export type Carried = { applied: string[]; failedAt: string | null }

/** Apply `patch` to each step after `from` (by name order) in `steps`; `test` runs zig build test in each. */
export function carry(steps: string, from: string, patch: string, opts = { test: true }): Carried {
  const applied: string[] = []
  for (const step of listSteps(steps).filter((s) => s > from)) {
    const dir = join(steps, step)
    // In a git repo, git apply reads the patch's paths from the repo's top and silently skips files outside the
    // folder it runs in: run it from the top with --directory pointing at this step. Outside a repo, run it here.
    const top = spawnSync('git', ['rev-parse', '--show-toplevel'], { cwd: dir, encoding: 'utf8' })
    const prefix = spawnSync('git', ['rev-parse', '--show-prefix'], { cwd: dir, encoding: 'utf8' })
    const inRepo = top.status === 0 && prefix.status === 0
    const cwd = inRepo ? top.stdout.trim() : dir
    const args = ['apply', '-v', '-p0', ...(inRepo ? [`--directory=${prefix.stdout.trim()}`] : []), resolve(patch)]
    const ok = (r: ReturnType<typeof spawnSync>) => r.status === 0 && !/Skipped patch/.test(String(r.stderr))
    if (!ok(spawnSync('git', [args[0]!, '--check', ...args.slice(1)], { cwd, encoding: 'utf8' }))) return { applied, failedAt: step }
    if (!ok(spawnSync('git', args, { cwd, encoding: 'utf8' }))) return { applied, failedAt: step }
    if (opts.test && spawnSync('zig', ['build', 'test'], { cwd: dir, stdio: 'inherit' }).status !== 0) return { applied, failedAt: step }
    applied.push(step)
  }
  return { applied, failedAt: null }
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const [from, patch] = process.argv.slice(2)
  if (!from || !patch) {
    console.error('usage: node scripts/carry.ts <fromStep | project/fromStep> <patch>')
    process.exit(2)
  }
  // A project's step is named with its folder: kv/02-index carries through code/projects/kv/steps.
  const [project, step] = from.includes('/') ? from.split('/') : [null, from]
  const steps = project ? join(STEPS, '..', 'projects', project, 'steps') : STEPS
  const r = carry(steps, step!, patch)
  console.log(`applied to: ${r.applied.join(', ') || 'none'}`)
  if (r.failedAt) {
    console.error(`stopped at ${r.failedAt}: the patch doesn't apply or its tests fail there; fix it by hand`)
    process.exit(1)
  }
}
