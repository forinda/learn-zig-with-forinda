---
title: "Precision and recall"
description: "Check your understanding of rare answers, the four cases, the line between yes and no, and what mistakes cost."
group: "Learning from data"
order: 6
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 45
step: 17-precision-and-recall
competency: "I can measure a model when one answer is rare, and draw the line between yes and no by what mistakes cost"
---

# Precision and recall

**Read first:** [Precision and recall](/ai/learning-from-data/17-precision-and-recall) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz An illness strikes 1 in 1000. A test is right in 99.9% of all cases. What do you know about it?
- [ ] It's excellent
- [x] Very little: always saying "healthy" would be right just as often
- [ ] It finds 99.9% of those who are ill
- [ ] It never gives a false alarm

Always ask first what the laziest model would get.
:::

::: quiz A model flags 50 mails as spam, and 40 of them are. There are 80 spam mails in all. What are its precision and recall?
- [ ] 50% and 80%
- [x] 80% and 50%
- [ ] 80% and 62.5%
- [ ] 40% and 80%

40 of the 50 flagged ones are right: 80%. And it found 40 of the 80: 50%.
:::

::: quiz You want fewer frauds to get away. Which way do you move the line, and what does it cost?
- [x] Down: recall goes up, and usually precision goes down
- [ ] Up: recall goes up, and usually precision goes down
- [ ] Down: both go up
- [ ] The line has no influence on it

You say yes more often. That catches more frauds, but more good payments too.
:::

::: quiz A miss costs 9 times as much as a false alarm, and the probabilities are honest. From which probability on do you say yes?
- [ ] 0.9
- [ ] 0.5
- [x] 0.1
- [ ] 0.09

1 / (1 + 9). Below that, the many false alarms cost more than the few misses.
:::

## Predict

```zig
const counts: Counts = .{ .caught = 0, .alarms = 0, .missed = 5, .quiet = 95 };
const a = counts.accuracy();
const b = counts.recall();
const c = counts.precision();
```

::: quiz What are `a`, `b` and `c`?
- [ ] 0.95, 0 and `nan`
- [x] 0.95, 0 and 0
- [ ] 0.95, 0.05 and 0
- [ ] 0, 0 and 0

It never said yes, so precision would be 0 / 0. `share` turns that into 0, so that nobody has to deal with a `nan`.
:::

## Fix it

```zig
pub fn recall(counts: Counts) f64 {
    return share(counts.caught, counts.quiet);
}
```

```text
error: 'rare.test.ten answers counted by hand' failed:
       actual 0.25, not within absolute tolerance 0.000000000001 of expected 0.6666666666666666
```

::: quiz What has to go in there instead of `quiet`?
- [ ] `alarms`
- [x] `missed`
- [ ] `caught`
- [ ] Nothing

Recall asks about all the frauds, and those are the caught and the missed ones. The quiet ones have nothing to do with it.
:::

## Build it

### Exercise

Build the step: the four counters, precision and recall, the area, and the cheapest line.

Then bring the whole stage together. Make a table with 5000 payments of 6 inputs, 2% of them fraud. Three inputs say something about it, one of them only together with another, and two are pure chance. Deal it out into three parts. Grow a forest, and learn logistic regression on scaled inputs. Choose everything with the second part: the depth of the trees, the number of steps, and the line, if a miss costs 20 alarms.

Tests first: no row is in two parts, and the scaling only knows the first part. Then report the result on the third part, once: precision, recall and cost, next to those of "always no". Which of the two models would you take? And is the difference larger than luck, from [Tests and confidence](/ai/statistics/11-tests-and-confidence)?

```sh
zig build test --summary all
```

## Stretch

With 2% fraud, a model sees 49 good payments for each fraud while it learns. Some people throw away most of the good ones first, until it's half and half. Others count each fraud 49 times. Try both with logistic regression. What happens to the recall at a line of 0.5? And what has happened to the probabilities, are they still honest? Then compare it with something much simpler: learn from everything, and just move the line.
