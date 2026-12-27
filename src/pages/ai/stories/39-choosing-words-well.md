---
title: "Choosing words well"
description: "Picking every word in proportion to its score sends one roll in ten to pieces the model thinks are wrong. Temperature, top-k and top-p narrow the field first, without touching a single weight."
group: "Stories"
order: 4
step: 39-choosing-words-well
---

# Choosing words well

The model is trained. Every step so far has written a story the same way: ask for the scores, turn them into shares,
and pick a piece in proportion to its share. A piece the model gives 1 chance in 2,000 gets picked about once in
every 2,000 pieces.

That sounds fair, and it is the problem.

Here is what the model at step 25,000 offers after **"Once upon a time there was a little"**:

```text
  piece                 score     share
   girl                 12.213   0.4965   (running 0.4965)
   boy                  11.099   0.1629   (running 0.6595)
   girl.                10.774   0.1178   (running 0.7773)
   boy.                  9.273   0.0262   (running 0.8035)
   bird                  8.779   0.0160   (running 0.8195)
   bird.                 8.701   0.0148   (running 0.8343)
   rabbit                8.291   0.0098   (running 0.8442)
   bunny                 8.225   0.0092   (running 0.8534)
   pupp                  7.803   0.0060   (running 0.8594)
   dog                   7.775   0.0059   (running 0.8653)
   bun                   7.744   0.0057   (running 0.8710)
   fish                  7.604   0.0049   (running 0.8759)
   bear                  7.519   0.0045   (running 0.8805)
   mouse                 7.478   0.0044   (running 0.8848)
```

The model knows what it is doing. *girl*, *boy*, *bird*, *rabbit*, *bunny*, *dog* — every one of those finishes the
sentence. `pupp` and `bun` are pieces rather than words, the cutting from [Clean
TinyStories](/ai/stories/35-clean-tinystories) showing through.

But the fourteen shown hold only **0.8848** between them. The other 2,034 pieces hold the rest. Each is tiny; there
are a great many of them.

## One roll in ten

Walking 40 places of a finished story and measuring the field at each:

```text
  place  top word   top-p 0.9 keeps   the tail (2,048 - 40) holds
      5  0.703         26 words      0.078
      6  0.661          2 words      0.004
      7  0.948          1 words      0.002
      8  0.202        185 words      0.378
      9  0.482          5 words      0.019
     10  0.224         24 words      0.073
     11  0.816         21 words      0.075
     12  0.118        115 words      0.295

over all 40 places: top-p 0.9 keeps 44.3 words on average,
and the 2,008 words outside the top 40 hold 0.098 of the chance between them
```

**0.098.** Roughly one pick in ten comes from the 2,008 pieces the model ranks below its top 40. In a sixty-piece
story that is about six pieces chosen from the part of the field the model is least sure about — and one wrong piece
sends everything after it somewhere wrong, because the next piece is chosen from a sentence that has already gone
astray.

Look at what that does:

```text
--- every word (what we had)
Once upon a time at the store next one day, the turtle made a special special corn.
Everyone worked very much and squeezed with it. The puppy was very quiet about. It
suddenly was so modest with wheels. It was full of joy.
```

The model is not confused. We asked it to be.

Note what is *not* wrong here. The grammar holds. "The puppy was very quiet about" is a sentence until the last word.
The damage is one piece at a time, in exactly the places where the model spread its chances thin.

## Three knobs, no new weights

Nothing below changes the model. Every one of them narrows the field before the roll.

### Heat

Divide every score by a number before working out the shares. Below 1 sharpens what the model already thinks; above 1
flattens it.

<play-heat />

At heat 0.1, *girl* takes almost the whole roll. At heat 2 the bars are nearly level, which means a piece the model
scored 7.4 is picked almost as often as one it scored 12.2.

Running the same seed up the scale:

```text
--- heat 0.1
Once upon a time there was a little girl named Sally. She was very curious and loved to
explore the world around her. One day, she saw a big tree in the woods. She wanted to try
it and see what was inside. She asked her mom if she

--- heat 0.5
Once upon a time there was a big chest. The people in the town was very big and it could
hear. The people around lived near the meadow and watched the world outside the house.

--- heat 1.0
Once upon a time at the store next one day, the turtle made a special special corn.

--- heat 1.5
Once upon a timeboel chose their family torint around his own from the beach. Jane pulled
it "rady job," Joy smiled, said "That was different ideas trying and now, only with."

--- heat 2.0
Once upon a time hill over inside running it. Lily's jaff me about from flowern't and
wished he might flying too hary anymore. Ellow fire too like silforting butterf arrived
```

Watch where it breaks. At 1.5 and 2.0 the words stop being words: *timeboel*, *torint*, *rady*, *jaff*,
*silforting*, *butterf*. The model does not work in words, it works in pieces, and at high heat it starts picking
pieces that do not join into anything. The tokenizer is suddenly visible.

### Top-k

Keep the k highest-scoring pieces, throw the rest away, and work out the shares again among the ones left.

<play-topk />

Nothing is lost when a piece is cut: its share is handed to the pieces that remain, which is why every solid bar
stands taller than its ghost. At k = 5, the 0.1 that was spread over 2,043 pieces goes to *girl*, *boy*, *girl.*,
*boy.* and *bird*.

The weakness is that k is a fixed count in a field that is not a fixed size. At place 7 above the model gave its top
piece 0.948 — it is sure, and 40 choices is 39 too many. At place 8 the top piece had 0.202 and the model needed 185
pieces to reach nine-tenths of its confidence — there, 40 is too few.

### Top-p

So count by share instead of by piece. Add the shares up from the highest down, and stop as soon as the total reaches
p.

<play-nucleus />

That gives a field that breathes: **1 piece where the model is sure, 185 where it is not, 44.3 on average** over the
story measured above. The cut follows the model's own confidence instead of overruling it.

## The four, side by side

Same seed, same opening, same weights:

```text
--- every word (what we had)
Once upon a time at the store next one day, the turtle made a special special corn.
Everyone worked very much and squeezed with it. The puppy was very quiet about.

--- heat 0.8
Once upon a time there was a cute choices. He was so excited and he tried to catch it,
but he didn't know because it was very important. Then the family set the guard out the door.

--- top-k, k = 40
Once upon a time there was a big, red car. The turtle was very beautiful. The string would
grow and the stream belongled to a woman. Suddenly the mouse stumbled in a peanut.

--- top-p, p = 0.9
Once upon a time there was a mouse who loved to bake. One day, the mouse was looking for
lots of new milk. Suddenly, he noticed a man and a sign. He quickly ran towards the wood,
looking for his home.
```

Top-p wins here, and it is the only one that reads like a story someone started telling. But be honest about what
this is: a model two-fifths of the way through its training, with 509,888 weights. *belongled* is not a word, and a
mouse looking for "lots of new milk" is not a plot. Choosing words well makes a model sound like itself. It does not
make it cleverer than it is.

## The check: heat near zero repeats

If heat sharpens the model's opinion, then at heat near 0 the highest score should always win, and the roll should
stop mattering. Six different seeds, same opening:

```text
the model at step 25000: six seeds, heat 0.01

  seed 1: the story below
  seed 2: the same, piece for piece
  seed 3: the same, piece for piece
  seed 4: the same, piece for piece
  seed 5: the same, piece for piece
  seed 6: the same, piece for piece

Once upon a time there was a little girl named Sally. She was very curious and loved to
explore the world around her. One day, she saw a big tree in the woods. She wanted to go
closer to the tree

all six the same: true

and at heat 1, for contrast:
  5 of the other 5 differ from the first
```

Six seeds, one story. At heat 1, all five differ. That is the whole claim, checked.

It is also the catch. A model at heat 0 is a model that writes exactly one story per opening, for ever. The quietest
setting is not the best one — it is the one with nothing left to say.

## In the project

The three ways, each narrowing the field before the roll:

<<< @/code/projects/ai/steps/39-choosing-words-well/src/choose.zig#how

Picking one piece:

<<< @/code/projects/ai/steps/39-choosing-words-well/src/choose.zig#pick

Keeping the top k, or the smallest group that reaches p:

<<< @/code/projects/ai/steps/39-choosing-words-well/src/choose.zig#keep

Writing a story, a piece at a time:

<<< @/code/projects/ai/steps/39-choosing-words-well/src/tell.zig#tell

```sh
zig build run -Doptimize=ReleaseFast -- write   # the four ways, side by side
zig build run -Doptimize=ReleaseFast -- heat    # the knob, 0.1 to 2.0
zig build run -Doptimize=ReleaseFast -- field   # how many pieces each place offers
zig build run -Doptimize=ReleaseFast -- steady  # six seeds at heat 0.01: one story
zig build run -Doptimize=ReleaseFast -- row     # the scores after one opening
```

`choose.zig` and `tell.zig` are new in this step, and `main.zig` changed. The other files are the same as before. All
of them are in `code/projects/ai/steps/39-choosing-words-well`.

::: code-group
<<< @/code/projects/ai/steps/39-choosing-words-well/src/choose.zig [choose.zig]
<<< @/code/projects/ai/steps/39-choosing-words-well/src/tell.zig [tell.zig]
<<< @/code/projects/ai/steps/39-choosing-words-well/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/stories/39-choosing-words-well) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
