---
title: "Its mistakes"
description: "Who gets mixed up with whom, what the network looks at, what its filters like best, and what it says to a picture of your own."
group: "Images"
order: 5
step: 26-its-mistakes
---

# Its mistakes

72.3% of the photos are right. That's a single number, and it doesn't tell you much. Which ones are wrong? And why? If you want to make a network better, that's where you look first.

## Who is taken for whom

For each photo, you know two things: what it shows, and what the network says. So make a table, with a row for each thing and a column for each answer. In [Precision and recall](/ai/learning-from-data/17-precision-and-recall), you had one with two rows and two columns. Now it's ten and ten. It's called a **confusion matrix**:

<play-mixed />

What's right is on the diagonal. Everything else is a mistake, and the mistakes aren't spread out evenly:

```text
2775 of 10000 are wrong. Mixed up most often:
   cat and dog     353
   car and truck   173
  bird and deer    147
  bird and cat     141
   cat and frog    140
```

Every eighth mistake is a cat taken for a dog, or the other way round. That makes sense: fur, four legs, two ears, and on a sofa. It hardly ever takes a car for a deer.

You also know recall and precision, now one of each for every thing:

```text
        found   right if it says so
plane   79.3%     73.4%
car     84.9%     83.5%
bird    60.2%     63.1%
cat     51.7%     54.9%
deer    67.1%     71.9%
dog     55.9%     64.5%
frog    81.1%     72.3%
horse   78.5%     74.1%
ship    84.0%     82.4%
truck   79.8%     79.2%
```

It finds 81% of the frogs, but only 72% of what it calls a frog is one. It says "frog" a bit too readily. Things made by people are easier for it than animals. A ship has the same shape every day. A cat can be anything from a ball to a line.

## The worst ones

Now sort the mistakes by how sure the network was. Those at the top are the most interesting: it was wrong, and had no doubt at all. Go through them yourself, in your terminal. Among the first few, there are:

- a van, which it takes for a car, with 100.0%. (To the data, it's a truck.)
- old cars with high wheels, which it takes for trucks
- a gull with its wings spread out, in front of a blue sky. It says plane.
- a green frog on brown leaves. The answer in the file is **cat**. The network says frog, with 99.7%.

Look at the last one again: it's a frog. The network is right, and the **data** is wrong. Somebody clicked on the wrong thing, years ago. That's quite common, even in famous collections. So before you change your network, look at your data. In no other way do you learn so much in ten minutes.

And is it right when it's sure?

```text
more than 90% sure: 3439 photos, 3294 of them right
less sure:          6561 photos, 3931 of them right
```

With more than 90%, it's right in 96 of 100 cases. Otherwise it's only 60. So the probability is worth something. A program could give the unsure photos to a person.

## Where does it look?

35,466 weights don't tell you why the network says "ship". But you can ask it: cover a part of the photo with a grey square, and see how the probability changes. If it stays the same, that part didn't matter. If it falls, it did:

<play-hide />

With the frog, it's the eyes that matter most. The car turns into a truck if you cover its windows, or the door. And the ship? There's so much left of it each time that no single place counts.

In your terminal, you can do that with the real photos. One of them shows a book with a plane on its cover. The network says plane, and that's right. But what mattered most to it was the red writing above. And a ship on a bright green sea is a frog to it, with 50%.

That's a real danger. A network learns whatever helps, not what you mean. If most planes are in front of the sky, then sky is a good reason to say "plane".

## What the filters like

Each filter of the first stage sees 12 × 12 pixels. You could print its weights, but numbers don't say much. Better ask: in which photos did it find the most, and where?

For the first stage, it's mostly edges and corners in certain colours, such as dark legs in front of something bright. In the last stage, there are filters whose three favourite photos all show red fire engines and trucks, and one with three cars on a white background. Nobody told them to look for that.

It doesn't always work out so nicely. The favourites of others are a truck, a boat and a car, and you can only guess what they have in common.

## Your own picture

And now yours. Below, the network from the last step runs in your browser, with all of its 35,466 weights:

<play-look />

It takes what the network needs, a square of 32 × 32 pixels. Each of them is the average of all pixels of your photo that it stands for.

Did it work? Then you've built something that sees, from the first derivative to here, and there isn't a single line in it that you don't know.

Or did it say something silly? Then think about why:

- **It knows ten things.** Show it something else, and it still says one of the ten. I painted a banana on a white background, and it said plane, with 96%. The probabilities always add up to 1, and "none of them" isn't one of the choices.
- **It has only seen a certain kind of photo.** There, the thing is in the middle and fills the picture. If yours is small and off to the side, help it with Size, Right and Down.
- **It's wrong for one photo in four** even with those it was made for.

Large networks today get more than 99% of these photos right. They're many thousand times larger, and have seen many millions of other pictures before. But they're made of the same parts.

::: tip Try it
Take a photo of a toy car, once on a table and once on grass. Does the answer change? Then cover the wheels with your hand.
:::

## In the project

The confusion matrix is only counting:

<<< @/code/projects/ai/steps/26-its-mistakes/src/mistakes.zig#confusion

The worst mistakes, and the grey square:

<<< @/code/projects/ai/steps/26-its-mistakes/src/mistakes.zig#worst

<<< @/code/projects/ai/steps/26-its-mistakes/src/mistakes.zig#cover

To find what each filter likes, only the best three photos are kept. A new one moves up in the list until there's a better one before it:

<<< @/code/projects/ai/steps/26-its-mistakes/src/mistakes.zig#likes

Your picture comes from a PPM file, the simplest of all formats. You know it from [Lines on pixels](/maths/drawing/27-lines-on-pixels). ImageMagick, for example, makes one from any photo:

```sh
magick photo.jpg my.ppm
```

<<< @/code/projects/ai/steps/26-its-mistakes/src/own.zig#ppm

A file from outside can contain anything. So `read` checks everything before it uses it: the numbers, the size, and whether all the pixels are there.

You need the photos in the folder `data` again. And copy `sight.net` from the last step into the folder of this one, next to `build.zig`. If it isn't there, the network learns once more, which takes a few minutes.

```sh
zig build run -Doptimize=ReleaseFast                     # the tables, and the worst mistakes
zig build run -Doptimize=ReleaseFast -- mixed            # one photo after another, and the table fills up
zig build run -Doptimize=ReleaseFast -- cover            # a grey square wanders over the photos
zig build run -Doptimize=ReleaseFast -- filters          # what each filter likes best
zig build run -Doptimize=ReleaseFast -- look my.ppm      # your own picture
```

How do you test whether covering finds the right place? With a network that only looks at a single pixel. Then you know what has to come out:

<<< @/code/projects/ai/steps/26-its-mistakes/src/mistakes.zig#test

`mistakes.zig` and `own.zig` are new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/26-its-mistakes`.

::: code-group
<<< @/code/projects/ai/steps/26-its-mistakes/src/mistakes.zig [mistakes.zig]
<<< @/code/projects/ai/steps/26-its-mistakes/src/own.zig [own.zig]
<<< @/code/projects/ai/steps/26-its-mistakes/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/images/26-its-mistakes) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
