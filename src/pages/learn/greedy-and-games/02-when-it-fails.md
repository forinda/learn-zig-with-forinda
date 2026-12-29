---
title: "Where greedy quietly stops working"
description: "Check your understanding of why no coin system's canonicality is visible in the algorithm, what it means for a greedy choice to make the rest unsolvable, and the test to apply before writing anything."
group: "Greedy and games"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 56-when-it-fails
competency: "I can prove a greedy choice is safe with an exchange argument"
---

# Where greedy quietly stops working

**Read first:** [Where greedy quietly stops working](/contests/greedy-and-games/02-when-it-fails) in Contests.
This lesson checks you understood it.

## Recall

::: quiz Taking the largest coin is right for {1,5,10,25} and wrong for {1,3,4}. What does that show?
- [ ] That {1,3,4} is a badly chosen coin system
- [x] That nothing about the algorithm says which case it is in — and everyday coins being canonical is exactly
  why the idea feels obviously right
- [ ] That greedy needs a coin of 1
- [ ] That the amounts were too small

Most people's intuition about making change was trained on a system where greedy happens to work.
:::

::: quiz With coins {3,5}, greedy reports no answer for 6, where 3+3 exists. Why is that worse than overspending?
- [ ] It is not worse; both are wrong
- [x] Because the greedy choice did not cost extra coins — it made the rest of the problem **unsolvable**, which
  is the sign that no exchange argument exists to be found
- [ ] Because it crashes
- [ ] Because 6 is small

Taking 5 from 6 leaves 1, which no coin covers.
:::

::: quiz What is the test to apply *before* writing a greedy algorithm?
- [ ] Run it against a brute force on small inputs
- [x] Can I write the swap? If you cannot write the exchange that makes an optimal answer agree with the greedy
  choice, there is probably no such exchange
- [ ] Check the coin system is canonical
- [ ] Measure the shortfall

"My examples pass" is not the test — stage 6 measured a greedy idea wrong on 17.5% of inputs and only 3% off.
:::

::: quiz The worst knapsack instance was `(w1 v3) (w11 v19) (w11 v31)` with room 11: greedy got 3 against 31.
What happened?
- [ ] The ratios were computed wrongly
- [x] Greedy took the tiny best-ratio item, which left 10 units of room and nothing that fits — the right answer
  ignores the best ratio entirely
- [ ] The room was too small for any answer
- [ ] Two items had the same weight

90% of the value lost, which is why "the shortfall is small in practice" is not an argument.
:::

## Predict

::: quiz The fractional knapsack takes the best value-per-weight first. Why does the exchange argument work
there and not for whole items?

- [x] Because with cutting you can swap any *fraction* of a worse-ratio item for the same weight of a better one
  — the swap needs a divisible quantity, and whole items do not provide it
- [ ] Because the fractional version has fewer items
- [ ] Because the ratios are different
- [ ] It works for both; the implementation differs

The same shape as step 55: the swap has to leave the rest of the problem alone, and here "the same weight" is
what guarantees that.
:::

## Fix it

::: quiz This greedy coin function has a bug beyond being the wrong algorithm. What?

```zig
pub fn greedyCoins(coins: []const u32, amount: u32) ?u32 {
    var left = amount;
    var used: u32 = 0;
    for (coins) |c| {
        while (c <= left) {
            left -= c;
            used += 1;
        }
    }
    return if (left == 0) used else null;
}
```

- [ ] It should return 0 for an amount of 0
- [x] It walks the coins **forwards**, so it takes the smallest coin first — with a coin of 1 it always returns
  `amount`, and the "greedy" behaviour never happens
- [ ] The `while` should be an `if`
- [ ] It needs to sort the coins

And it still returns a correct-looking answer for every amount, which is why this survives a test that only
checks `!= null`. Walking backwards is what makes it greedy.
:::

## Build it

```text
$ cd code/projects/contests/steps/56-when-it-fails
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

Two claims about greedy coins are checked separately over 3,000 random systems, because they fail differently.

### Exercise

Find the smallest non-canonical coin system that contains a 1 — that is, the smallest set where greedy is wrong
at some amount. Then write the function that *decides* canonicality without checking every amount up to a
guessed bound, and say which bound you are trusting and why.

Then take one problem from this step and write the exchange argument you would have needed. Say exactly where it
breaks. Doing that once is worth more than reading three proofs that work.
