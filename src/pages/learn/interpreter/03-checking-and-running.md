---
title: "Checking and running"
description: "Check your understanding of type checking before running, names set on every path, and tree-walking evaluation."
group: "An interpreter"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 03-evaluator
competency: "I can turn text into a program a computer can run"
---

# Checking and running

**Read first:** [Checking and running](/projects/interpreter/03-checking-and-running) in Projects. This lesson checks you understood it.

## Recall

::: quiz Why does ride check types before running, when Python checks while running?
- [ ] Checking first is faster
- [x] A script error mid-race would leave a rider not knowing what to do; found before the race, it's just a message
- [ ] Python doesn't check types at all
- [ ] The VM can't hold types

A checked script can't fail while it runs.
:::

::: quiz After an if, which locals does the checker count as set?
- [ ] Those set in either branch
- [x] Those set in both branches, ignoring a branch that always returns
- [ ] Those set in the then-branch
- [ ] All of them, once any is set

Every path that reaches a use must have given the name a value.
:::

::: quiz Why does the evaluator return Plan and Value with no error?
- [x] The checker has proved every type is right, so nothing it does can fail (Debug builds still check each unwrap)
- [ ] Errors are ignored
- [ ] Zig can't return errors from recursive functions
- [ ] It returns steady on any error

A wrong `.boolean` would panic in a Debug test, not give a wrong answer.
:::

## Predict

```sh
ride run riders/default.ride --energy 55 --plan recover
```

::: quiz What does it print?
- [ ] steady
- [ ] attack
- [x] recover
- [ ] an error: energy must be under 20

Already recovering and under 60: stay easy until properly back.
:::

## Fix it

```zig
.@"return" => |r| return e.expr(r.value),
```

```text
src/eval.zig:35:44: error: expected type 'error{OutOfMemory}!?value.Plan', found 'value.Value'
src/value.zig:11:19: note: union declared here
```

::: quiz What's wrong?
- [ ] expr should return a Plan
- [x] expr returns a Value; the plan is its `.plan`, which the checker made sure it is: `e.expr(r.value).plan`
- [ ] return can't be used in a switch
- [ ] Value needs a cast

The checker's guarantee is what makes `.plan` safe.
:::

## Build it

### Exercise

A `say "..."` statement (with the string literals from lesson 1): the script can add a line to the race feed, like
`say "going for it"`. The evaluator collects them; `ride run` prints them before the plan. Tests first.

```sh
zig build test --summary all
```
