---
title: "The order of adjectives"
description: "Check your understanding of a rule nobody is taught, of the difference between learning a rule and learning the examples, and of judging with a writer."
group: "Stories"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 40
step: 36-adjective-order
competency: "I can tell whether a network learned a rule or learned the examples, by holding a pair back"
---

# The order of adjectives

Read [the step](/ai/stories/36-adjective-order) first. These questions are about the two ways to be right about a rule,
and about how a writer can be made to judge.

## Recall

::: quiz Why does counting pairs of adjectives get 100% on ordinary phrases and 50% on the held-back ones?
- [ ] Its counts are too small to be reliable on rare words
- [x] It holds one fact per pair of words. It has every pair it saw, and nothing at all for a pair it didn't
- [ ] The held-back phrases are harder to read
- [ ] It counts kinds, not words, and the held-back kinds are missing

496 pairs of adjectives, 496 separate facts, none of them joined up. Ask about the one pair it never saw and there is
nothing to look up, so it guesses.
:::

::: quiz The network is trained on right phrases only, with no wrong ones and no labels. Where does its judgement come from?
- [ ] From a second output that says right or wrong
- [ ] From the wrong phrases it is shown as counter-examples
- [x] From the chances it gives words. A phrase it finds likelier is the one it prefers, so two orders can be compared
- [ ] From the order of the words in its vocabulary

It only ever learns to guess the next word. Reading a phrase both ways and comparing the two totals turns that writer
into a judge, without training anything new.
:::

::: quiz What does "the network learned one order, not a list of pairs" mean in terms of its weights?
- [ ] It keeps the eight kinds in an array and sorts them
- [x] Each kind sits somewhere on one line, and what comes first is whatever sits earlier. Pairs it never saw fall out of that line for free
- [ ] It stores all 496 pairs more cheaply
- [ ] It guesses the kind of each word and then applies the printed rule

7,760 weights can't hold a phrase book for 44 words, and don't need to. One line through all eight kinds settles all 56
pairs, including the two that were never shown.
:::

::: quiz Why hold back **pairs of kinds** rather than a few adjectives?
- [ ] Single words are too rare to measure
- [ ] It makes the training set smaller
- [x] A held-back word would still be read in the right place by its neighbours. A held-back pair leaves nothing to look up, so only a learned rule can answer
- [ ] Kinds are easier to count than words

Hold back the word `green` and every other colour still tells you where colours go. Hold back size-beside-colour and
counting has no way in at all, which is exactly the gap a rule crosses and a table doesn't.
:::

## Predict

The judge compares two totals. Here is the one that makes them:

```zig
pub fn surprise(net: *const Gpt, graph: *Graph, own: []const Id, phrase: Phrase) !f64 {
    const text, const next = try both(graph.arena, phrase);
    const scores = graph.at(try net.scores(graph, own, text));
    var sum: f64 = 0;
    for (next, 0..) |answer, i| sum += @log(graphs.share(scores.values[i * scores.cols ..][0..scores.cols], answer));
    return sum;
}
```

::: quiz What does `surprise` return for "the tall green knife", roughly, and what would a bigger number mean?
- [ ] A number between 0 and 1, and bigger means likelier
- [x] A negative number, about −15, and nearer to 0 means likelier
- [ ] A positive number counting the words it got right
- [ ] The number of weights the phrase used

Every chance is below 1, so every log is negative and the sum is too. The right order scored −14.89 and the swapped one
−18.69, so the right one is nearer to 0 and wins. Adding logs is multiplying chances: it's the chance of the whole
phrase, written so the numbers stay usable.
:::

## Fix it

`onlyHeld` builds a phrase from one of the held-back pairs of kinds. This version looks right:

```zig
pub fn onlyHeld(random: std.Random, which: usize) Phrase {
    const pair = held[which];
    var phrase: Phrase = .{ .len = 4 };
    phrase.words[0] = random.uintLessThan(u8, starts.len) + 1;
    for (pair, 1..) |kind, at| phrase.words[at] = @intCast(first_adjective + 4 * @backingInt(kind) + random.uintLessThan(usize, 4));
    phrase.words[3] = @intCast(first_noun + random.uintLessThan(usize, nouns.len));
    return phrase;
}
```

The tests say otherwise:

```text
thread panic: integer overflow
src/adjectives.zig:138:80: in onlyHeld
    for (pair, 1..) |kind, at| phrase.words[at] = @intCast(first_adjective + 4 * @backingInt(kind) + random.uintLessThan(usize, 4));
                                                                               ^
```

::: quiz The arrow points at the multiplication. What overflows, and how is it fixed?
- [ ] `phrase.words` is a `[7]u8` and 4 × 4 doesn't fit in a byte
- [ ] `first_adjective` is a `comptime_int` and can't be added to a runtime number
- [x] `Kind` has eight values, so `@backingInt` gives a `u3`, and the multiplication happens in `u3`. Cast to `usize` first
- [ ] `random.uintLessThan(usize, 4)` can return 4

The kinds go up to 7, so a `u3` holds them, and 4 × 4 = 16 doesn't fit. `4 * @as(usize, @backingInt(kind))` does the sum
in a type that's wide enough. The nasty part: in `ReleaseFast` this doesn't panic, it wraps, so the colour adjective
quietly comes out as an opinion one and the phrase being measured isn't the phrase you meant. The measurement said the
network was worse than guessing, and the network was fine.
:::

## Build it

### Exercise

Build the step: the words and kinds, right phrases and swapped ones, the two held-back pairs of kinds, the counting
table, and the writer that judges by surprise.

Then measure both judges. Train on right phrases with the held-back pairs left out, and test on phrases whose only two
adjectives are such a pair. Counting should land near 50% and the network near 100%. Then check all 56 pairs of kinds
and count how many the network has the wrong way round.

Tests first: a phrase in order is allowed and a swapped one isn't. A phrase of only the held-back kinds is in the right
order, and both of its adjectives really are of the two kinds asked for. The table knows every pair it saw and has a
count of zero, both ways round, for a pair it didn't.

If you'd like more: the step holds back two pairs of kinds and the network still gets both. Find out how far that goes. Hold back more and
more pairs, picked so the ladder stays joined up, and then pick some that break it into two halves with nothing
crossing between them — say the first four kinds never beside the last four. Measure the 56 pairs each time, and say
which held-back pairs the network still gets and which it can only guess at. Then explain the line that separates them
in terms of what one order can and can't reach.

```sh
zig build test --summary all
```
