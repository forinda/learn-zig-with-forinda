---
title: "AI from scratch in Zig"
description: "Nine stages from a first formula to a model that writes stories and follows instructions: the maths, a neuron, a network that learns, images, words, attention, and a GPT trained on TinyStories."
sidebar: "false"
---

# AI from scratch in Zig

A language model is a pile of numbers and a loop. These eight stages build one, in Zig, from a first formula to a
transformer that writes stories — the autograd engine, the optimiser, the tokenizer and the attention all written
here, with no library doing the interesting part.

Start at the maths if you need it; it assumes school arithmetic and builds the rest. Every claim is checked with
numbers, including the ones about how well the model does.

<track-index track="ai" />

Stage 9 closes with [what the training taught](/ai/assistant/notes): the findings from the whole run together,
including the ones that did not work.
