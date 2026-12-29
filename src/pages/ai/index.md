---
title: "AI from scratch in Zig"
description: "Ten stages from a first formula to a model that writes stories and follows instructions: the maths, a neuron, a network that learns, images, words, attention, and a GPT trained on TinyStories."
sidebar: "false"
---

# AI from scratch in Zig

A language model is a pile of numbers and a loop. These ten stages build one, in Zig, from a first formula to a
transformer that writes stories — the autograd engine, the optimiser, the tokenizer and the attention all written
here, with no library doing the interesting part.

Start at the maths if you need it; it assumes school arithmetic and builds the rest. Every claim is checked with
numbers, including the ones about how well the model does.

This is the longest track on the site, and the one the Maths track leads into. It is also the only one whose
result can disappoint: the stages end with a model that was actually trained, and what it does well and badly is
written down either way.

<track-index track="ai" />

Stage 9 closes with [what the training taught](/ai/assistant/notes): the findings from the whole run together,
including the ones that did not work.
