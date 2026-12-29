---
title: "Proving a greedy choice is safe"
description: "Check your understanding of how the swap produces the sort order, what the exchange argument does not claim, and why a wrong ordering being badly wrong is the comfortable case."
group: "Greedy and games"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 55-exchange
competency: "I can prove a greedy choice is safe with an exchange argument"
---

# Proving a greedy choice is safe

**Read first:** [Proving a greedy choice is safe](/contests/greedy-and-games/01-exchange) in Contests. This
lesson checks you understood it.

## Recall

::: quiz What does the exchange argument give you beyond a proof?
- [ ] A faster algorithm
- [x] The sort order — the comparison falls out of the algebra of the swap, so you do not guess an ordering and
  test it
- [ ] A bound on the error
- [ ] A way to avoid sorting

Which is why it is worth doing before you write anything.
:::

::: quiz The exchange argument for intervals shows that *an* optimal answer contains the earliest-ending
interval. Why does the wording matter?
- [ ] It does not; both readings are the same
- [x] Because it does **not** say that interval is in *every* optimal answer — confusing the two is how people
  end up believing wrong greedy algorithms
- [ ] Because some optimal answers are shorter
- [ ] Because the intervals might not be sorted

The weaker claim is the one that is true, and it is enough.
:::

::: quiz Sorting by length alone was wrong on 95.8% of inputs by 16.3% on average. Why is that called the
comfortable case?
- [ ] Because 96% is nearly always
- [x] Because you would notice — the dangerous kind is wrong on 17.5% of inputs and only 3% off, which passes
  your own tests and fails the judge's
- [ ] Because the average overspend is small
- [ ] Because the worst case was bounded

Stage 6 measured that dangerous kind. A near-miss is harder to catch than a disaster.
:::

::: quiz Why does `lessThan` compare `a.length * b.weight < b.length * a.weight` rather than the ratio?
- [ ] Because multiplication is faster
- [x] Because cross-multiplying keeps it in integers — the ratio needs division, and comparing floats for an
  ordering invites ties that are not ties
- [ ] Because the ratio is undefined for zero weight
- [ ] Because the order is reversed otherwise

The same move as [stage 9](/contests/geometry/01-cross-product)'s cross product: stay in integers.
:::

## Predict

::: quiz Two jobs have the same length-to-weight ratio. What does the sort do, and does it matter?

- [x] It leaves them in either order, and it does not matter — the swap algebra gives equality in that case, so
  both orders cost exactly the same
- [ ] It picks the heavier one first
- [ ] The result is wrong
- [ ] It depends on the sort's stability

Worth checking rather than assuming: the derivation gives `<=` for "at least as good", and equality is the case
where the swap is free.
:::

## Fix it

::: quiz This comparison looks like the derivation and is wrong. Where?

```zig
fn lessThan(_: void, a: Job, b: Job) bool {
    return a.length * a.weight < b.length * b.weight;
}
```

- [ ] The operands should be swapped
- [x] It multiplies each job's own two fields instead of crossing them — the derivation gives
  `a.length * b.weight`, which compares the two *ratios*; this compares two products that mean nothing
- [ ] It should be `<=`
- [ ] Nothing

An easy typo to make and a hard one to see, because the expression is symmetric and looks balanced. It also
happens to be right whenever all the weights are equal, which is what a small test often uses.
:::

## Build it

```text
$ cd code/projects/contests/steps/55-exchange
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The schedule is checked against every permutation of up to 7 jobs, the intervals against every subset of up to
14, and both wrong orderings are asserted to be wrong on most inputs.

### Exercise

Write the exchange argument for the version where jobs have deadlines and a late job earns nothing. Say what the
swap is before you write the code; the comparison is not the one above.

Then find an ordering problem where **no** exchange argument exists, and say how you know. The honest test is not
"my examples pass" — it is "can I write the swap?" If you cannot, there is probably no such exchange, and
[step 56](/contests/greedy-and-games/02-when-it-fails) is about why.
