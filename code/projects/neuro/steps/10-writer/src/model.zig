//! A network that reads words: each word is a list of numbers it learns, and a few of them, joined, are the inputs.

const std = @import("std");
const Allocator = std.mem.Allocator;
const corpus = @import("corpus.zig");
const matrix = @import("matrix.zig");
const Matrix = matrix.Matrix;
const Net = @import("net.zig").Net;
const probability = @import("probability.zig");

// #region model
/// How many numbers stand for a word.
pub const size = 8;

pub const Model = struct {
    vectors: Matrix, // a row for each word in the vocabulary
    net: Net,
    inputs: []f32, // the rows of the words being read, one after another
    input_slopes: []f32,

    /// Reads `context` words at a time, and chooses between `answers` answers.
    pub fn init(arena: Allocator, random: std.Random, context: usize, answers: usize) !Model {
        const vectors: Matrix = try .init(arena, corpus.vocabulary.len, size);
        for (vectors.data) |*v| v.* = 0.1 * random.floatNorm(f32); // close to 0, so learning decides where they go
        return .{
            .vectors = vectors,
            .net = try .init(arena, random, context * size, 32, answers),
            .inputs = try arena.alloc(f32, context * size),
            .input_slopes = try arena.alloc(f32, context * size),
        };
    }

    /// The probability of each answer, given these words.
    pub fn forward(m: Model, words: []const u8) []const f32 {
        for (words, 0..) |word, i| @memcpy(m.inputs[i * size ..][0..size], m.vectors.row(word));
        return m.net.forward(m.inputs);
    }
    // #endregion model

    // #region learn
    /// Reads these words, then moves every weight, and the words' own numbers, towards the right answer. Returns the
    /// loss before the move.
    pub fn learn(m: Model, words: []const u8, right: usize, rate: f32) f32 {
        const loss = probability.loss(m.forward(words), right);
        m.net.backward(m.inputs, right, m.input_slopes);
        m.net.descend(rate);
        for (words, 0..) |word, i| {
            for (m.vectors.row(word), m.input_slopes[i * size ..][0..size]) |*v, slope| v.* -= rate * slope;
        }
        return loss;
    }
    // #endregion learn

    // #region similarity
    /// How alike two words' numbers are: 1 when they point the same way, 0 when they have nothing in common, -1 when
    /// they are opposite (cosine similarity).
    pub fn similarity(m: Model, a: u8, b: u8) f32 {
        const x = m.vectors.row(a);
        const y = m.vectors.row(b);
        return dot(x, y) / (@sqrt(dot(x, x)) * @sqrt(dot(y, y)));
    }
    // #endregion similarity
};

fn dot(a: []const f32, b: []const f32) f32 {
    var total: f32 = 0;
    for (a, b) |x, y| total += x * y;
    return total;
}
