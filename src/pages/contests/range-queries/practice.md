---
title: "Practice: range queries"
description: "Six problems about picking the structure rather than writing it, including counting inversions with a Fenwick tree that holds counts instead of sums."
sidebar: "false"
---

# Practice: range queries

Six problems on stage 3. The structures are already written — `fenwick.zig` and `lazy.zig` are in the step — so the
work is reading the constraints and saying which one fits. That is the skill the stage teaches, and these exercise
it rather than your typing.

The scaffolds and tests are in `code/projects/contests/steps/18-practice`. Write each function in `problems.zig` and
run `zig build test` after each one.

## Before you start

For each problem, write down two things before any code: the structure you are reaching for, and the sentence in the
constraints that made you reach for it. If you cannot write the second, you are guessing, and the
[decision table](/contests/range-queries/05-choosing) is there for exactly that moment.

## The problems

**1. Static range sums.** An array that never changes, and many range-sum queries. The smallest possible answer, and
it is first so the rest have something to be compared against.

Write it as two functions, not one: build the table, then answer queries against it. Folding the build into the
query is the tempting shape — one call, no setup — and it quietly makes $q$ queries cost $O(nq)$ instead of
$O(n + q)$, which is the thing [the first page](/contests/range-queries/01-when-nothing-changes) argues against.

**2. Point updates with range sums.** Updates and queries interleaved. The structure follows directly from the last
four pages; the detail worth care is that every update lands before any query is answered, rather than being applied
as it arrives.

**3. Static range minimums.** No updates, and the question repeats. The reference solution here is deliberately the
obvious loop — your job is to decide whether a sparse table is warranted, and at the test's sizes the answer is no.
Deciding not to build something is a real answer, and it is the one this problem is for.

**4. Range add, range sum.** Both ends of the stage at once. Lazy propagation, and nothing simpler will do.

**5. Counting inversions.** How many pairs `i < j` have `xs[i] > xs[j]`? The obvious answer is $O(n^2)$ and the
constraints rule it out.

This is the one worth the time. It is a Fenwick tree used for something that is not a sum at all: walk the values
left to right keeping a count of how many of each value have been seen, and for each new value ask how many already
seen are larger than it. That question is a range sum **over counts**, and the inversions the value closes are
exactly that number.

The trap is repeated values. The test draws from 0 to 5 over 14 elements on purpose, so repeats are everywhere — a
rank-based method that resolves ties the wrong way is then wrong on nearly every case, which is far easier to debug
than being wrong on one case in a thousand.

**6. The first prefix to reach a target.** With every value non-negative, find the smallest count whose running
total is at least `target`. Asking `prefixSum` for each count in turn is $O(n \log n)$; binary-searching over it is
$O(\log^2 n)$. A Fenwick tree can be **descended** instead — settling one bit of the answer at a time from the top
down — for a single $O(\log n)$ walk. Zeroes in the array are where this goes wrong, and the test includes them.

One precondition worth writing down, because it is not "every value is non-negative": the **total** must fit in an
`i64` as well. The tree adds with wrapping, so a total past the limit turns negative, the descent reads that block
as small enough to step into, and the subtraction that follows overflows — a trap in a Debug build and a wrong
answer in a ReleaseFast one. Decide what bound on $n$ and the values your solution needs, and say so.

<details>
<summary>Reference solutions</summary>

Read these after you have solved each one, or after you are properly stuck.

::: code-group
<<< @/code/projects/contests/steps/18-practice/src/problems.zig [problems.zig]
<<< @/code/projects/contests/steps/18-practice/src/fenwick.zig [fenwick.zig]
<<< @/code/projects/contests/steps/18-practice/src/lazy.zig [lazy.zig]
:::

</details>

Problems 5 and 6 are each checked against their obvious version on thousands of random cases — inversions against
counting every pair, and the descent against walking the prefixes one at a time. Write those comparisons for your
own solutions before reading the references: both problems have a tempting version that is right on the examples
you would choose and wrong on ties or zeroes, and only a random search over small cases will tell you which you
wrote.
