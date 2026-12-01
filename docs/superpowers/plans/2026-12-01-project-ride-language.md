# Project 3: An Interpreter (a script language for Tour's riders) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (Felix: in-session, no subagents). Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The third project. Learners build `ride`, a small language for computer riders' tactics, and its
interpreter: a lexer, a parser, a checker, a tree-walking evaluator, then a bytecode compiler and virtual machine.
The last step puts it in Tour: computer riders read their tactics from `.ride` files, and the game's own rules,
rewritten as a script, give exactly the same races.

**Architecture:** Site: a third project group "An interpreter" (slug `interpreter`, code folder
`code/projects/ride/`), pages `src/pages/projects/interpreter/01-..05-*.md`, lessons in the Course. Steps 01–04 are the
`ride` program alone (`ride tokens|check|run file.ride`); step 05 is a copy of Tour (step 67) with `ride` as a path
package in `packages/ride/`, as Project 2 carried `kv`.

**Spec:** docs/superpowers/specs/2026-11-28-course-design.md ("the first projects after the parts"); Felix
(2026-12-01): the interpreter is a script language for Tour's computer riders.

## The language (decided here; Felix 2026-12-01: "as simple as Python")

Python's look: indentation for blocks, `if`/`elif`/`else:`, `name = value`, `and`/`or`/`not`, `True`/`False`, `#`
comments, `return`. A script is a rider's tactics:

```python
# The game's own tactics (choosePlan in src/sim/race.zig), as a script.
if energy < 20:
    return recover
if plan == recover and energy < 60:
    return recover
if to_go < 1000:
    return attack
if terrain == climb and keen and energy > 50:
    return attack
return steady
```

- Runs once per rider per second; `return` gives the plan (`steady`, `attack`, `recover`); falling off the end is
  `steady`.
- Inputs, read-only: `energy` (0–100), `to_go` (metres), `terrain` (`flat`, `climb`, `descent`), `keen`, `plan` (the
  current plan). Values: numbers (f64), `True`/`False`, terrain and plan names. Assignment makes a local name
  (`tired = energy < 20`); an input can't be assigned to.
- Operators as Python: `== != < <= > >=`, `+ - * /`, `and or not`, parentheses.
- **No loops and no functions** (Python has both; `ride` leaves them out on purpose): a script always ends, in time
  proportional to its length. The game runs it eight times a second per race, so it must never hang. Functions without
  recursion are the Stretch.
- Indentation as Python: the lexer tracks a stack of indent widths and emits INDENT and DEDENT tokens; mixing tabs and
  spaces, or a dedent to a width never seen, is an error.
- Errors at `file:line:col` with the line and a caret; every error caught by `check` before a race starts (unknown
  names, a number compared with a terrain, `if` on a number, assigning to an input), so running can't fail.

## Global Constraints

- Zig 0.17.0; CI on three systems; every snippet, error and timing run for real and quoted verbatim.
- Zig blocks ≤ 15 lines; no AI attribution; small code (the interpreter a few hundred lines).
- Step 05 must not change any race unless a script is given: the built-in rules stay the default.

## Review Focus

1. A script with a syntax error at any position (a random token deleted or swapped, a line indented wrongly): one error with a correct line and
   column, never a crash or a hang; seeded fuzzing over the parser.
2. Type errors are all caught by `check`: a script that passes `check` never fails at run time, for any inputs
   (property test over random inputs).
3. The tree-walker and the VM agree on every script and every input (differential test over random scripts and inputs).
4. The game's rules as a script give the same 200 races as `choosePlan`, seed for seed.
5. A deeply nested expression (10 000 parentheses) is an error, not a stack overflow.

---

### Task 1: Site entries

`src/course.ts` projects: `{ slug: 'interpreter', code: 'ride', title: 'An interpreter', buildsOn: ['file-io',
'structure', 'data-structures', 'chance-and-computer-riders'], competencies: ['I can turn text into a program a
computer can run', 'I can make an interpreter fast and safe to embed'] }`; `src/groups.ts`; home page and README.

### Task 2: Code steps 01–05 (`code/projects/ride/steps/`)

- **01-lexer** — `lexer.zig`: tokens with line and column (a labeled-switch state machine, as Part 8's course lexer),
  NEWLINE, INDENT and DEDENT from an indent stack (blank and comment-only lines ignored, as Python); `ride tokens
  file.ride`. Tests: every token kind; positions; indentation (nested, back two levels at once, inconsistent);
  unknown characters reported with position.
- **02-parser** — `ast.zig` (tagged unions; nodes in one array, indexes not pointers), `parser.zig`: statements by
  recursive descent, expressions by precedence climbing; errors with line, column and a caret; nesting limit.
  `ride check file.ride` (syntax only here). Tests: precedence (`1 + 2 * 3`, `a or b and c`); errors; fuzzing.
- **03-evaluator** — `check.zig` (names and types, before running), `eval.zig` (tree-walking over the AST with an
  `Inputs` struct); `ride run file.ride --energy 30 --to-go 800 --terrain climb --keen`. Tests: the game's rules give
  `choosePlan`'s answer for a grid of inputs; checked scripts never fail at run time (random inputs).
- **04-bytecode** — `compile.zig` (AST to bytecode: a stack machine, jumps for `if`/`and`/`or`), `vm.zig`; `ride
  disasm file.ride`; `zig build bench`: a million decisions, tree-walker vs VM vs native `choosePlan`. Tests: the VM
  and the tree-walker agree on random scripts and inputs.
- **05-in-the-race** — Tour (step 67) with `packages/ride`; `riders/*.ride` give computer riders their tactics
  (`--tactics riders/` for `stats` and the game); a script is checked when loaded, errors stop the race before it
  starts. Tests: the game's rules as `riders/default.ride` give the same 200 races as `choosePlan`; a script that
  attacks from the start loses energy and races. `stats` timed native vs scripted.

### Task 3: Project pages 01–05

`01-a-lexer.md` (what an interpreter is, the pipeline, tokens, positions, a state machine), `02-a-parser.md` (grammar,
recursive descent, precedence climbing, an AST as data, errors people can read), `03-checking-and-running.md` (types
and names before running, tree-walking, why no loops), `04-bytecode.md` (stack machines, compiling, jumps, a VM loop,
measured), `05-in-the-race.md` (embedding a language, loading and checking, deterministic results, what real embedded
languages add: Lua, sandboxing, limits).

### Task 4: Lessons 01–05

Competencies as Task 1: 01–03 the first, 04–05 the second. Exercises: 01 string literals for messages; 02 `x += 1`
style augmented assignment; 03 a `say "..."` statement for the race feed; 04 constant folding; 05 a script per rider name.
Stretch (05): functions without recursion, keeping the always-ends guarantee.

### Task 5: Art

`public/art/agama-ride.svg`: Agama with a script scroll beside a rider.

### Task 6: Check and PR

All checks on three systems; self-review against the Review Focus; PR with rulings.
