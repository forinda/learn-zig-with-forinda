---
title: "Checking and running"
description: "Types and names checked before anything runs, so a script can't fail mid-race; names set on every path; did-you-mean; and a tree-walking evaluator with no errors of its own, held to the game's own rules on every input."
group: "An interpreter"
order: 3
step: 03-evaluator
---

# Checking and running

A tree that parses can still be nonsense: `if energy:` (is 73 true?), `terrain == 3`, `return energy` (a number
isn't a plan). Python would find these while running, and stop with an error. For a script in a race, "while
running" is the worst moment: the race is on, eight riders in, and one of them has no idea what to do. So `ride`
finds every mistake **before** anything runs. A script that passes the checker can't fail while it runs.

## Values and types

<<< @/code/projects/ride/steps/03-evaluator/src/value.zig#values

Four kinds of value: numbers, `True`/`False`, terrains and plans. The terrain and plan names are the same as
Tour's, so the last step can hand them over directly. `Inputs` is what the race tells a script, and `Type` is a
value's kind without the value: the checker works with types alone.

## The checker

The checker walks the tree once and gives every expression a type, or an error:

<<< @/code/projects/ride/steps/03-evaluator/src/check.zig#expr

The rules are short. Arithmetic and `<` need numbers; `and`, `or` and `not` need `True` or `False` (Python
would accept `if energy:`, and mean "not zero", which is rarely what anyone meant); `==` needs the same type on both
sides; an `if` needs `True` or `False`; `return` needs a plan.

### Names set on every path

A local name must have a value on **every** path that reaches its use:

```python
if keen:
    push = 60
if energy > push:     # and if keen was False?
    return attack
```

```text
c3.ride:3:13: error: push has no value here
    if energy > push:
                ^
```

So the checker tracks, for each point in the script, the names certainly set. After an `if`, that's the names set
on both sides; a side that always returns doesn't count, since nothing after the `if` runs that way:

<<< @/code/projects/ride/steps/03-evaluator/src/check.zig#block

### Did you mean?

```text
c1.ride:1:4: error: enrgy has no value here, did you mean energy?
    if enrgy < 20:
       ^
```

A name the checker doesn't know is compared with every name it does, by **edit distance**: how many single letters
have to change to turn one into the other ([Part 5](/guide/data-structures/29-edit-distance)). One or two away, and it
suggests it.

## Running: walking the tree

The **evaluator** runs a checked tree directly: to run a statement, look at what kind it is and do that; to get an
expression's value, get its children's values and combine them:

<<< @/code/projects/ride/steps/03-evaluator/src/eval.zig#block

<<< @/code/projects/ride/steps/03-evaluator/src/eval.zig#expr

Look at its return types: `Plan` and `Value`, with no error in them (the only error is running out of memory for
locals). It has no way to fail, and needs none: `.boolean` on a value the checker proved is a boolean can't be wrong.
In a Debug build Zig still checks every one of those unwrappings, so a checker bug would show up as a panic in the
tests, not as a wrong answer.

`and` and `or` are **short-circuit**, as in Python: `a and b` doesn't look at `b` when `a` is `False`.
Zig's own `and` does that, so the evaluator gets it for free.

```text
$ ride run riders/default.ride --energy 15
recover
$ ride run riders/default.ride --energy 55 --plan recover
recover
$ ride run riders/default.ride --to-go 800
attack
$ ride run riders/default.ride --terrain climb --keen --energy 70
attack
$ ride run riders/default.ride --terrain climb --energy 70
steady
```

## Held to the game's rules

The script was written to do what `choosePlan` does. A test makes sure of it, on every combination of inputs that
matters: energy 0 to 100, five distances, every terrain, keen or not, every current plan. That's 9 090 decisions, and
each must match:

<<< @/code/projects/ride/steps/03-evaluator/src/eval.zig#test-same

And the promise "checked means it runs" is tested too: 20 000 damaged scripts, and every one the checker accepts is
run on random inputs, which must never panic:

<<< @/code/projects/ride/steps/03-evaluator/src/eval.zig#fuzz

::: tip Try it
Write `riders/cautious.ride`: never attack above effort until the last 500 m, and recover whenever energy is under
40. Check it, then `ride run` it with a few inputs.
:::

## In the project

`src/value.zig`, `src/check.zig` and `src/eval.zig` are new; `main.zig` checks every script and has `ride run`.
The project's files:

::: code-group
<<< @/code/projects/ride/steps/03-evaluator/src/check.zig [check.zig]
<<< @/code/projects/ride/steps/03-evaluator/src/eval.zig [eval.zig]
<<< @/code/projects/ride/steps/03-evaluator/src/value.zig [value.zig]
<<< @/code/projects/ride/steps/03-evaluator/src/main.zig [main.zig]
<<< @/code/projects/ride/steps/03-evaluator/build.zig [build.zig]
<<< @/code/projects/ride/steps/03-evaluator/build.zig.zon [build.zig.zon]
<<< @/code/projects/ride/steps/03-evaluator/riders/default.ride [riders/default.ride]
<<< @/code/projects/ride/steps/03-evaluator/src/ast.zig [ast.zig]
<<< @/code/projects/ride/steps/03-evaluator/src/lexer.zig [lexer.zig]
<<< @/code/projects/ride/steps/03-evaluator/src/parser.zig [parser.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/projects/ride/diffs/03-evaluator.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/interpreter/03-checking-and-running) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
