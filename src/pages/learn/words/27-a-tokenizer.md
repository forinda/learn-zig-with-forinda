---
title: "A tokenizer"
description: "Check your understanding of pieces that grow out of pairs, why no text is unknown any more, and what the number of pieces costs."
group: "Words"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 45
step: 27-a-tokenizer
competency: "I can build a tokenizer that learns its pieces from a text, and gets every text back byte for byte"
---

# A tokenizer

**Read first:** [A tokenizer](/ai/words/27-a-tokenizer) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz Which pair does the tokenizer join first in "banana band"?
- [ ] `ba`
- [x] `an`
- [ ] `na`
- [ ] `nd`

`an` comes up three times: b**an**ana, ban**an**a and b**an**d. `ba` and `na` come up twice.
:::

::: quiz The tokenizer has never seen the word "xylophone". What happens?
- [ ] It gets the number for unknown words
- [ ] The program stops with an error
- [x] It becomes several small pieces, single bytes if need be
- [ ] The tokenizer learns it on the spot

All 256 bytes have a number from the start. So every text can be written with them.
:::

::: quiz Why does the order of the pairs matter when you encode a new text?
- [ ] It's faster that way
- [x] Later pairs are made of earlier ones
- [ ] The commonest pairs have to be at the end of the text
- [ ] It doesn't matter

`the` can only be joined once `he` exists. In another order, you'd get other tokens than those that the network has learned with.
:::

::: quiz You go from 1,000 pieces to 50,000, and learn them from a text of 1,000 words. What's the trouble?
- [ ] The text gets longer
- [ ] Unknown words come back
- [x] There aren't that many pairs that come up twice, and most pieces would be too rare to learn anything about
- [ ] A u16 is too small

The program would stop long before. And even with more text, a piece needs to come up often for its weights to learn something.
:::

## Predict

```zig
var tokens = [_]u16{ 'a', 'b', 'a', 'b', 'b', 'a' };
const out = join(&tokens, .{ 'a', 'b' }, 256);
```

::: quiz What's in `out`?
- [x] 256, 256, 'b', 'a'
- [ ] 256, 256, 256
- [ ] 256, 'b', 'a'
- [ ] 'a', 'b', 256, 'b', 'a'

`a b` is there twice, and both times it's joined. `b a` at the end is another pair: the order counts.
:::

## Fix it

```zig
if (from + 1 < tokens.len and tokens[from] == pair[0] and tokens[from + 1] == pair[1]) {
    tokens[to] = number;
    from += 1;
}
```

```text
error: 'tokens.test.three equal letters have two pairs, but only one of them can be joined' failed:
       slices differ. first difference occurs at index 1 (0x1)

       ============ expected this output: =============  len: 2 (0x2)

       [0]: 256
       [1]: 97

       ============= instead found this: ==============  len: 3 (0x3)

       [0]: 256
       [1]: 256
       [2]: 97
```

::: quiz What's wrong?
- [ ] `number` has to be `pair[0]`
- [x] It has to be `from += 2`: the second one of the pair is already in the new piece
- [ ] `to` has to move by 2 as well
- [ ] `from + 1 < tokens.len` lets it read too far

This way, "hug" becomes "h", "ug" and once more "g". The text gets a letter too many at every place.
:::

## Build it

### Exercise

Build the step: learn the pairs, encode, decode.

Then make it better for English. Most tokenizers don't join across the border of a word: they first cut the text before every space, and then count pairs only inside of these pieces. So " the" can become a token, but "the little tree" can't.

Tests first: no piece has a space anywhere but at its start. Every text still comes back byte for byte. And a text without any spaces gives the same pieces as before. Then learn 1,024 pieces from a whole book, with both ways, and encode another book. Which one needs fewer tokens for the book that it hasn't seen?

If you'd like more: encoding goes through all pairs, even through those that aren't in the text at all. With 50,000 pieces, that's slow. Do it the other way round: look at the pairs that are in the text, and join the one with the smallest number first, until none is left. Check that you get the same tokens, and measure how much faster it is for a short sentence.

```sh
zig build test --summary all
```
