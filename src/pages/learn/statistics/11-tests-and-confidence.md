---
title: "Tests and confidence"
description: "Check your understanding of the bootstrap, what 95% means, comparing two models on the same examples, and the best of many."
group: "Statistics"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 40
step: 11-tests-and-confidence
competency: "I can say how sure a measured result is, and whether one model is really better than another"
---

# Tests and confidence

**Read first:** [Tests and confidence](/ai/statistics/11-tests-and-confidence) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz How does the bootstrap make a new test set out of the old one?
- [ ] It leaves out half of the examples
- [ ] It puts the examples in a new order
- [x] It draws just as many, and puts each one back before the next draw
- [ ] It changes the examples a little

Without putting them back, you'd get the same examples in another order, and the mean would always be the same.
:::

::: quiz What does a 95% interval promise?
- [ ] The next result lies in it with 95%
- [ ] 95% of the examples lie in it
- [x] Of many intervals made like this, about 95 in 100 hold the true value
- [ ] The model is right in 95% of all cases

It's a promise about the method. A single interval holds the truth or it doesn't, and you can't see which.
:::

::: quiz Two models got the same 1000 pictures. Which ones tell you who's better?
- [ ] All 1000
- [ ] Those that both got right
- [x] Only those that one got right and the other wrong
- [ ] Those that both got wrong

Where both are right or both are wrong, the difference is 0.
:::

::: quiz You try 100 settings, and report the best result on the test set. What's wrong?
- [ ] Nothing, the best is the best
- [ ] 100 is too few
- [x] The winner was partly just lucky, so the number is too good
- [ ] You should report the average of all 100

Choosing is a kind of learning, and it learns the test set's chance. Measure the winner once more, on examples that nobody has used yet.
:::

## Predict

```zig
const share = luck(random, &.{ 1, 1, 1 }, 100_000);
```

::: quiz What is `share`, roughly?
- [ ] 0.05
- [ ] 0.125
- [x] 0.25
- [ ] 1

Three coins fall in 8 ways. In two of them, all three go the same way, up or down. So 2 of 8: three wins out of three don't prove anything.
:::

## Fix it

```zig
pub fn middle(numbers: []const f64) Interval {
    const cut = numbers.len / 40; // 2.5% at each end
    return .{ .low = numbers[cut], .high = numbers[numbers.len - 1 - cut] };
}
```

```text
error: 'confidence.test.the middle 95% of 0 to 999' failed:
       expected 25, found 974
```

::: quiz What's missing?
- [ ] The cut has to be 5% at each end
- [x] The numbers have to be in order first, or it simply takes two of them by chance
- [ ] The mean
- [ ] Nothing, the test is wrong

Without sorting, `low` can even be above `high`. With results by chance, you'd hardly notice, because every number looks plausible. So test it with numbers where you know the answer.
:::

## Build it

### Exercise

Build the step: the interval, the bootstrap, and `luck`.

Then find out **before** a test how many mails you need. Suppose the new filter really is 2% better: of all mails, only the new one gets 4% right, and only the old one 2%. With 500 mails, how often does `luck` come out below 5%? Write `found(random, mails, rounds)`, which makes up that many test sets and counts.

Tests first: if both are equally good, 3% each, it's below 5% in at most about 5 of 100 cases. With 2000 mails, a real lead is found much more often than with 500. How many mails do you need so that you find it in 8 of 10 cases? Would you have guessed that?

```sh
zig build test --summary all
```

## Stretch

Play the trap through to the end. Make 20 filters that are all right in 90% of all cases, test them on 500 mails, and pick the best. Then test the winner on 500 fresh mails. Do that 1000 times. How much does it lose on average? Now give the filters different truths, from 88% to 92%. Do you still pick the best one? How often, and what helps more: twice as many mails, or half as many filters?
