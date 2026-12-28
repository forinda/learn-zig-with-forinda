---
title: "What the training taught"
description: "Notes from the whole run: ten hours of training, four ways of making the model an assistant, and the measurement mistakes that each took a day to find. Every number here came out of a program."
sidebar: "false"
---

# What the training taught

These are the notes from training a 509,888-weight language model on one desktop and then trying four ways of
making it do what it is told. They are kept together because the useful part is not any single number — it is
the pattern across them, and most of that pattern is about measuring rather than about models.

Every number below came out of a run on a Ryzen 5 5600G. Nothing here is quoted from a paper.

## The run

Sixty thousand steps, **10.2 hours**, and it finished at **2.4823 nats a piece** on text it never learned from —
**0.9136 bits a character**.

The target was 2.145 nats, and getting to that number took more care than reaching it did. The published figure
for a model this size is 1.297, which is nats over a **512-piece** vocabulary; ours cuts text into **2,048**
pieces, so each piece carries more characters and a fair comparison has to convert. Done properly: 1.297 nats over
2.37 bytes a piece is 0.7895 bits a character, which over our 3.92 bytes a piece is 2.145 nats.

So the run **missed by 0.124 bits a character**, about 16% in nats.

The useful question was whether more steps would have closed it. The last of the run answers that:

| steps | mean loss |
|---|---|
| 48,000–54,000 | 2.5115 |
| 54,000–60,000 | 2.5050 |

**0.0065 per six thousand steps against a gap of 0.34.** Fifty more hours would not have done it, and no amount of
patience was the missing ingredient. [The training run](/ai/stories/38-the-training-run) has the whole curve.

One thing that did not matter, measured because it was cheap to measure: stopping and resuming **with** the
optimiser's state and **without** it agree to three decimals by the end of the run.

## Four ways to make it an assistant

The through-line for all of these: ask for a thing eighteen different ways, fifty times each, and count how often
the model wrote a story containing it.

| | obeyed | what it cost |
|---|---|---|
| the base model | 8.9% | — |
| [fine-tuning](/ai/assistant/41-fine-tuning), 1,500 steps | **16.1%** | all 509,888 weights |
| [LoRA](/ai/assistant/42-lora), ten times the rate | 13.9% | 66,816 numbers — **7.6× fewer** |
| [preferences](/ai/assistant/43-preferences) (DPO) | **0.0%** | the model's ability to write |

**Fine-tuning worked.** 8.9% to 16.1%, and a paired test puts the chance of that being luck at 0.0000.

**LoRA matched it on a fourteenth of the numbers** — 13.9% against 16.1%, and the test cannot tell those two
apart (0.1666). It needed ten times the learning rate to get there. At the fine-tune's own rate it moved the loss
5.9% and obedience to 12.4%, which is a real gain (0.0125) but short of the full fine-tune by a gap that is also
real (0.0224). So the rate mattered, and the way to see that it mattered was to measure the behaviour and not
only the loss.

**Preferences barely worked, instructively.** The best of eight runs took "prefers the better answer" from 46.0%
to 49.0%, and every setting that pushed harder than that damaged the writing without buying any more preference.
At 1e-3 the model prefers the better answer **less often than when it started**, 32.5%, writes
`Once upon a time!!!!!!!!` and scores **0 of 900** on obedience. Preferring the better of two *given* answers never
asks the model to produce anything — so a model can score well on it while assigning almost no probability to every
text. Eight runs, three betas, no setting where the preference rose and the writing held still.

Then [four-bit weights](/ai/assistant/44-quantising), which is a different axis: **12.8× smaller** for 0.286 nats,
and it still writes stories, just with more broken words. Squashing the embedding, the blocks and the unembedding
separately costs 0.0354 + 0.1981 + 0.0493 = 0.2828, against 0.2861 for all at once — **the damage is additive**,
so there is no clever part to protect.

## What measuring taught

This is the part that transfers. Every one of these cost real time, and none of them was a modelling mistake.

**A measurement you have not checked is not a measurement.** Four steps scored answers by "is the asked-for thing
in it", and `cat cat cat cat cat.` passes. [Judging answers](/ai/assistant/45-judging) built a judge against a
written guide and 24 hand-scored answers: a rule alone reaches kappa 0.312, the model alone 0.265, and the two
together **0.609**. Each is nearly useless alone because each is blind along one axis.

**Measure the thing you are not optimising.** The preference runs looked like a success until the loss on plain
stories went in beside them. That number was in step 41 and got dropped in step 43, which is the only reason a
wrecked run read as a good one. The program now says so outright when the model comes apart.

**Tuning on your own test set flatters you.** The judge's thresholds fitted to all 24 answers score 0.742. Fitted
to 23 and scored on the one held back, 0.609. Both are arithmetic; only the second is a result.

**A right number applied to the wrong thing is still wrong.** The judge's first thresholds came from the model's
held-out loss on long text, 2.62. A short answer scores worse than a long one whatever its quality, so nearly
everything fell into "bad" and the judge scored −0.019 — chance. The number was real and carefully measured, and
it did not describe the texts it was being used on.

**A test that never runs is worse than no test.** `quant.zig`'s six tests sat in the file without being registered
in the test block. The suite reported 200 passing and looked healthy. Adding one line took it to 206 — and one of
them failed immediately.

**That failing test was wrong, not the code.** It asserted a block's largest weight came back *exactly*; the scale
is an f32, so it comes back to about seven digits. Twice more this happened: a LoRA test asserted the frozen
weights get zero slopes when they must get slopes (the chain to an adapter runs through them), and `kappa` had a
divide-by-zero I only found while writing a quiz about it. **Three of the most useful failures were tests
asserting more than the design promised.**

**A check can pass while guaranteeing nothing.** The frontmatter check for a track's own page required
`hidden: true`. The theme reads `sidebar`. The check passed for months while the thing it existed to prevent
happened on every one of those pages.

**Look at the thing, not only at the number.** The four-bit model's loss says "worse"; reading what it writes says
"worse in this specific way, and still usable". The preference model's loss said "excellent".

## The honest summary

A model of 509,888 weights can be taught to follow an instruction, and LoRA will do it on a fourteenth of the
numbers. It can be stored in four bits for an eighth of the space. It cannot be trained on preferences, and it
cannot judge its own answers.

The research plan said this would happen at exactly this point — *from here on, use an open pretrained model
beside your own: yours is too small to be a good assistant* — and these are the numbers behind that sentence
rather than a reason to take it on trust.
