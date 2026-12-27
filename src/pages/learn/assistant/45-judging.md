---
title: "Judging answers"
description: "Check your understanding of why a judge needs checking, what kappa adds to a percentage, and why thresholds tuned on the answers they are scored against always flatter."
group: "Assistant"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 35
step: 45-judging
competency: "I can write a scoring guide, build a judge against it, and report what the judge is worth without flattering it"
---

# Judging answers

Read [the step](/ai/assistant/45-judging) first. These questions are about what each judge can see, what kappa adds
to an agreement rate, and why a number tuned on its own test is not a result.

## Recall

::: quiz "cat cat cat cat cat cat." passes the rule every step since fine-tuning has used. What does that tell you about those earlier measurements?
- [x] They measured obedience and nothing else — which was enough to compare models that were all trying to write stories, but would break the moment a model found that answer
- [ ] They were wrong, and the earlier steps' numbers should be discarded
- [ ] They were measuring fluency without saying so
- [ ] Nothing: no model would ever produce that answer

The rule was never wrong about what it measured. It was being read as if it measured more. That is the usual way a
measurement fails.
:::

::: quiz The answer with the lowest loss of all 24 — 1.52 — is a fluent story about a dog when a cat was asked for. What does that show?
- [x] The model is judging how much the text resembles its training data, not whether the answer is good; those are unrelated whenever the question is obedience
- [ ] The model prefers dogs to cats
- [ ] The loss was measured wrongly for that answer
- [ ] The thresholds need to be lower

It is the single clearest case in the set: the best score the fluency judge can give, handed to an answer that
fails the instruction completely.
:::

::: quiz Nine of the 24 answers are bad. A judge that answers "bad" every time agrees with the hand scores 37.5% of the time. Why does the step report kappa beside the agreement rate?
- [x] Because an agreement rate counts the agreement chance would have given anyway, and kappa subtracts it — that always-bad judge scores 0.000, which is what it deserves
- [ ] Because kappa is always larger, which looks better
- [ ] Because the scores are ordered, and kappa accounts for the ordering
- [ ] Because agreement rates cannot be compared between judges

A test in the step asserts exactly this case: 0.75 on agreement, 0.000 on kappa.
:::

::: quiz The first thresholds came from the model's held-out loss on long text, 2.62, and gave kappa −0.019. What was wrong with starting there?
- [x] A short answer scores worse than a long one whatever its quality, so thresholds set from long text put almost every answer in "bad"
- [ ] 2.62 was measured on the wrong model
- [ ] The loss should have been measured in bits, not nats
- [ ] Nothing was wrong; the model simply cannot judge

The number was real and carefully measured. It was being applied to texts it did not describe, which is a
different mistake and a harder one to notice.
:::

## Predict

::: quiz Tuned on the 24 answers, the rule-and-model judge scores kappa 0.742. Leaving each answer out and tuning on the other 23 scores 0.609. Which would you report, and why?
- [ ] 0.742, since it uses all the data and is therefore the better estimate
- [x] 0.609 — the thresholds that produced 0.742 were chosen knowing every answer they were then scored on, so that number says how well the judge fits answers it has already seen, not how well it would judge a new one
- [ ] The average of the two
- [ ] Neither; 24 answers is too few for any number

The gap between them *is* the overfitting, made visible. A step that reported only 0.742 would not be lying about
the arithmetic and would still be misleading.
:::

## Fix it

Here is kappa:

```zig
pub fn kappa(self: Agreement) f64 {
    return (self.rate() - self.expected) / (1 - self.expected);
}
```

::: quiz What happens when a judge and I both score every answer `bad`, and what should the code do about it?
- [x] `expected` is 1, so this divides by zero: perfect agreement with nothing to disagree about, where kappa is genuinely undefined rather than 1 — the honest fix is to say so instead of returning a number
- [ ] It returns 1, which is correct
- [ ] It returns 0, which is correct
- [ ] Nothing: `expected` can never reach 1

Kappa asks how much agreement beats chance, and when chance already predicts everything the question has no
answer. Returning 1 would report a perfect judge on evidence that contains no information at all.
:::

## Build it

### Exercise

Build the step: the guide, the hand-scored set, the three judges, and the agreement.

Write the guide *before* you write any answers, and write the reason beside every score. Both orderings matter — a
guide written after the answers describes the answers rather than the standard, and a score with no reason cannot
be argued with later.

Make sure the set contains answers that defeat each judge, or the comparison proves nothing. A test in the step
checks exactly that: at least six answers the rule gets wrong.

```sh
zig build test --summary all
zig build run -Doptimize=ReleaseFast -- guide
zig build run -Doptimize=ReleaseFast -- judges
zig build run -Doptimize=ReleaseFast -- best
```

## Stretch

The step is honest about three limits, and two of them are things you can fix.

- **Get a second scorer.** Hand the 24 answers and the guide to somebody else, with the scores removed, and
  measure their kappa against yours. If two people reading the same guide agree at 0.6, then a judge at 0.609 is
  doing as well as a person — and if they agree at 0.95, the judge has much further to fall short.
- **Put an interval around 0.609.** You have the tools from
  [tests and confidence](/ai/statistics/11-tests-and-confidence). Resample the 24 answers with replacement, redo
  the leave-one-out judging each time, and report the range rather than the point. Decide in advance what width
  would make you stop quoting the number.
- **Try an answer the judge has never seen a shape of.** A story that mentions a cat once, in the last four words,
  after a hundred words about a bicycle. Score it yourself first, then run the judge. Being able to predict where
  a judge fails is most of what trusting it means.
