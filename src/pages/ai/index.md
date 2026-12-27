---
title: "AI from scratch in Zig"
description: "Eight stages from a first formula to a language model that writes stories: the maths for AI, a neuron, a network that learns, convolutions, images, words, attention, and a GPT trained on TinyStories."
hidden: true
---

# AI from scratch in Zig

A language model is a pile of numbers and a loop. These eight stages build one, in Zig, from a first formula to a
transformer that writes stories — the autograd engine, the optimiser, the tokenizer and the attention all written
here, with no library doing the interesting part.

Start at the maths if you need it; it assumes school arithmetic and builds the rest. Every claim is checked with
numbers, including the ones about how well the model does.

<track-index track="ai" />
