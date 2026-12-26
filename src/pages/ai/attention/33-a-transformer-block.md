---
title: "A transformer block"
description: "Look back, then think about it. One block can't go on with a simple pattern, and two find out all by themselves how to do it."
group: "Attention"
order: 4
step: 33-a-transformer-block
---

# A transformer block

A F C H D **A F C H** … What comes next?

D, of course. But how did you know? You looked for the last H, and then you read what came **after** it. Those are two steps. And one attention layer can only do one.

So we need layers on top of each other. All large language models consist of the same part again and again: the **transformer block**. You already have everything that goes into it.

## Look back, then think

A block has two halves:

1. **Look back.** The [heads](/ai/attention/31-many-heads) find what matters in the words before. Their arrows are turned, so they know the [distances](/ai/attention/32-word-order).
2. **Think.** A small, plain network works on what was found: first four times as wide, then `relu`, then narrow again. Each word does that on its own, without looking at the others.

And around both halves, there are two old friends:

- the **way past**, from [Residual connections](/ai/deeper-networks/21-residual-connections): a half only *adds* something to the word
- **levelling**, from [Dropout and normalising](/ai/deeper-networks/20-dropout-and-normalising): before each half, the numbers of a word are moved to the mean 0 and the deviation 1

<play-block />

Sixteen numbers go in, and sixteen come out. That's why you can stack as many blocks as you like. Each one works with what those before it have found.

With two heads, such a block has 3,168 weights. About two thirds of them are for thinking.

## Two blocks find a trick

Now give it the task from the beginning. Some random letters, between 4 and 10 of them, come again and again. The network should say which one is next. The pattern has a different length each time, so counting back a fixed distance doesn't help.

```text
a pattern that comes again
  one block                    42% right
  two blocks                   97% right
```

One block can't do it, and two can. How? Have a look inside:

<play-copy />

In the first block, each letter mostly looks at the one right before it. So after that, each one knows: "I'm an H, **and there was a C before me**." In the second block, the last letter asks: "Who had an H before them?" And that's exactly the letter that comes next!

Nobody told it to do that. The first block learned to prepare something that only the second one needs. In papers, this is called an **induction head**, and it's been found in large language models too. It's one reason why you can show them an example, and they go on in the same way.

## What is each part good for?

Take one part away, train again, and see what happens. Four networks for each line:

```text
a pattern that comes again
  two blocks                   97% right
  two, without the way past    65% right
  two, without levelling       96% right

the sum of the last three
  one block                    91% right
  one, without thinking        70% right
```

The **way past** matters a lot. Without it, each block has to pass on everything itself, or it's lost.

For **thinking**, I took another task. The words are numbers from 0 to 7. Each is the sum of the last three, and after 7 it starts again at 0. So 3, 7, 2 is followed by 12 − 8 = 4. Heads can find the three numbers, but they're not good at arithmetic. With the small network, it works much better.

And **levelling**? Nothing! In a network with two blocks, you don't need it. So why does everybody build it in? Try it with more blocks:

<play-tower />

Each block adds something that depends on how large its input is. So the numbers grow, and then what's added grows too. After 24 blocks without levelling, a word's vector is more than a hundred thousand long, and in some networks over two million. With levelling, it's about 20. Large models have dozens of blocks. There, it wouldn't work without.

::: tip Try it
In the figure with the letters, take a pattern where one letter comes twice. Where does the second block look then? And why is it sometimes wrong, even though the pattern has already begun again?
:::

## In the project

`pass` is the whole block. You can switch each part off, and that's how the table was made:

<<< @/code/projects/ai/steps/33-a-transformer-block/src/block.zig#block

`Stack` puts blocks on top of each other. The same weights are used for each word, but each block has its own:

<<< @/code/projects/ai/steps/33-a-transformer-block/src/block.zig#stack

```sh
zig build run -Doptimize=ReleaseFast            # both tables, six threads, in about 30 seconds
zig build run -Doptimize=ReleaseFast -- copy    # two trained blocks go on with a pattern
zig build run -- pass                           # a word's vector on its way through six blocks
zig build run -- tower                          # 24 blocks, with and without levelling
zig build run -Doptimize=ReleaseFast -- learn   # one block and two learn side by side
```

The graph didn't need anything new this time. One test sets the last weights of both halves to 0. Then the block finds nothing, and each word has to come out exactly as it went in:

<<< @/code/projects/ai/steps/33-a-transformer-block/src/block.zig#test

`block.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/33-a-transformer-block`.

::: code-group
<<< @/code/projects/ai/steps/33-a-transformer-block/src/block.zig [block.zig]
<<< @/code/projects/ai/steps/33-a-transformer-block/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/attention/33-a-transformer-block) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
