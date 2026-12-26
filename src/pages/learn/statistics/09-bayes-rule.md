---
title: "Bayes' rule"
description: "Check your understanding of rare things and false alarms, turning a conditional probability round, weights that add up, and naive Bayes."
group: "Statistics"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 40
step: 09-bayes-rule
competency: "I can work out how much a piece of evidence changes what's likely"
---

# Bayes' rule

**Read first:** [Bayes' rule](/ai/statistics/09-bayes-rule) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz One in 1000 parts is broken. A camera finds every broken one, and wrongly sorts out 1% of the good ones. What share of the sorted-out parts is really broken?
- [ ] 99%
- [ ] 50%
- [x] About 9%
- [ ] 0.1%

Of 1000 parts, 1 is broken and found. Of the 999 good ones, about 10 are sorted out. So it's 1 of 11.
:::

::: quiz A piece of evidence turns up equally often, whether it's true or not. What does it change?
- [x] Nothing
- [ ] It makes it a little more likely
- [ ] It makes it 50%
- [ ] That depends on what you believed before

The odds get multiplied by 1. What counts is only how many times as often it turns up in one case as in the other.
:::

::: quiz Why does the filter add up logarithms?
- [ ] Because logarithms are always between 0 and 1
- [x] Because adding logarithms is multiplying the odds, once for each word
- [ ] So that long mails become spam
- [ ] Because words can't be counted otherwise

Each word multiplies the odds. As logarithms, they're weights to add up, and nothing gets too small for an f64.
:::

::: quiz What's naive about naive Bayes?
- [ ] It only knows two classes
- [ ] It believes every mail
- [x] It treats the words as if they didn't depend on each other
- [ ] It counts each word once more than it was seen

*click* and *here* often come together, so together they say less than twice as much. Naive Bayes counts both in full, and is too sure.
:::

## Predict

```zig
const once = after(0.5, 0.8, 0.2);
const twice = after(once, 0.8, 0.2);
```

::: quiz What are `once` and `twice`, rounded?
- [ ] 0.8 and 0.8
- [x] 0.8 and 0.94
- [ ] 0.8 and 0.64
- [ ] 0.4 and 0.16

The odds start at 1 to 1, and each time they get multiplied by 4. So 4 to 1, that's 0.8, and then 16 to 1, that's 16 / 17.
:::

## Fix it

```zig
fn share(filter: *Filter, entry: *const Entry, side: usize) f64 {
    return entry.seen[side] / filter.words[side];
}
```

```text
error: 'bayes.test.a word seen only in spam, and one seen only in real mails' failed:
       actual nan, not within absolute tolerance 0.000000000001 of expected 0.5
```

::: quiz Where does the `nan` come from?
- [ ] From a mail without any words
- [x] One word weighs plus infinity, the other minus infinity, and together that's not a number
- [ ] From dividing 0 by 0 in `after`
- [ ] The words aren't in the list

*money* was never in a real mail, so there's a division by 0, and *tonight* never in spam, so there's the logarithm of 0. Count each word once more than you saw it: `(entry.seen[side] + 1) / (filter.words[side] + known)`.
:::

## Build it

### Exercise

Build the step: the rule, the weights, and the filter.

A wrong answer isn't always equally bad. Spam in your inbox is a nuisance, but a real mail that disappears may cost you a race. So don't draw the line at 50%. Write `best(filter, mails, cost)`, which tries different limits. `cost` says how many times as bad a lost real mail is as spam that gets through. It returns the limit with the smallest cost.

Add five nasty mails yourself, for example real ones with *free* and *win*, and spam with *the ride on sunday*. Tests first: at cost 1, the limit makes no more mistakes than 50% does. A higher cost never makes more real mails disappear. And which limit would you use for your own mails?

If you'd like more: afilter that has only words can't tell *not free* from *free*. Count **pairs** of words as well, so *click here* gets a weight of its own. How many different pairs are there in 40 mails, and how often do you see most of them? Does the filter get better with them, or only surer? And why would you need far more mails for three words in a row?

```sh
zig build test --summary all
```
