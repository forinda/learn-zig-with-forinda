# Contributing

Thank you for helping. Fixes are welcome at any size: a typo, a wrong output, a confusing sentence, a bug in a step.
For something bigger (a new page, a new project, a change to how a part teaches), open an issue first so we can agree
on it before you write it.

## Ground rules

- **Zig 0.17.0, and everything is run.** Every snippet, error message, program output and timing on the site comes
  from running real code with Zig 0.17.0, quoted exactly. Don't write an output you haven't seen. If you change code,
  run it again and update what the page quotes.
- **Steps are complete projects.** `code/steps/NN-slug/` (and a project's `code/projects/<name>/steps/NN-slug/`) must
  build and pass `zig build test` on its own. CI checks that on Linux and Windows; the macOS leg is out while hosted
  arm64 runners never get a machine, so a macOS-only difference is on you to catch. A step changes the one before it
  by the lesson's concept, and nothing else.
- **A fix flows forward.** A bug in step 20 is usually also in steps 21 to 67. Fix it in the first step that has it,
  then carry it through the rest (below).
- **Keep the game light.** Tour teaches; it isn't trying to be a full cycling simulator. Prefer the smallest change
  that shows the concept.

## Setting up

You need Zig 0.17.0, Node 24 and pnpm.

```sh
pnpm install
pnpm dev     # the site at http://localhost:5173
```

## Changing a step

```sh
cd code/steps/20-some-step
zig build test
```

To carry a fix from one step into every later one, make it in the first step, save it as a patch, and let
`scripts/carry.ts` apply and test it in each later step. It stops at the first step where the patch doesn't apply,
and names it: fix that one by hand and carry on from there.

```sh
git diff --no-prefix --relative=code/steps/20-some-step > fix.patch
node scripts/carry.ts 20-some-step fix.patch
```

For a project's steps, name the step with its project: `node scripts/carry.ts kv/02-index fix.patch`.

Then regenerate the "what changed" diffs, since they're made from the steps:

```sh
pnpm diffs
```

## Writing a page

Each topic has a Guide page (`src/pages/guide/<part>/NN-name.md`, or `src/pages/projects/<project>/NN-name.md` for a
project) and a lesson with the same name (`src/pages/learn/<part or project>/NN-name.md`). A project's pages end with
`## In the project` instead of `## In the game`. Open a page next to the one you're writing and follow its shape:

- **Guide pages** teach the concept first. Headings name the concept, examples cover its variations, and
  `## In the game` comes last, with the step's code included from the step folder (`<<< @/code/steps/...#region`),
  never pasted. Code blocks are 15 lines or fewer.
- **Lessons** check understanding: Recall (quizzes), Predict (a snippet and what it does), Fix it (a real compiler
  error, copied exactly), Build it (an exercise, tests first). A part's last lesson has a Stretch.
- **Plain language.** Short sentences, terms explained the first time they're used, no "simply" or "just".
- **Art** is Agama, the course's lizard: hand-drawn SVG in `public/art/`, in the style of the existing ones.

## Before you open a pull request

```sh
pnpm test        # page rules and script tests
pnpm check       # templates and frontmatter
pnpm steps       # every step builds and passes (pnpm steps 20 for just the matching ones)
pnpm diffs       # if any step changed
pnpm build       # the site builds, links resolve
```

CI runs the same on Linux and Windows. In the pull request, say what you changed and why, and paste any output
you quote from a run.

## License of contributions

By contributing, you agree that your contribution is licensed under the same terms as the part of the project it goes
into: code under the [GNU AGPL v3.0 or later](LICENSE), and written content and art under
[CC BY-SA 4.0](LICENSE-CONTENT).
