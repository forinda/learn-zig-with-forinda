//! Writes down every operation while it calculates, and then finds all slopes by itself, from the end back to the start.

const std = @import("std");
const kernels = @import("kernels.zig");
const Allocator = std.mem.Allocator;

// #region grid
/// Numbers in rows and columns, with a slope for each. A single number has one row and one column.
/// Inputs that nobody changes can do without slopes: then `slopes` is empty.
pub const Grid = struct {
    rows: usize,
    cols: usize,
    values: []f64,
    slopes: []f64,

    pub fn init(arena: Allocator, rows: usize, cols: usize) !Grid {
        const both = try arena.alloc(f64, 2 * rows * cols);
        @memset(both, 0);
        return .{ .rows = rows, .cols = cols, .values = both[0 .. rows * cols], .slopes = both[rows * cols ..] };
    }

    /// Without slopes, for the inputs of a `dot`.
    pub fn fixed(arena: Allocator, rows: usize, cols: usize) !Grid {
        const values = try arena.alloc(f64, rows * cols);
        @memset(values, 0);
        return .{ .rows = rows, .cols = cols, .values = values, .slopes = &.{} };
    }
};
// #endregion grid

// #region shape
/// How the numbers of a row form a picture: one layer after another, and each one row by row.
pub const Shape = struct {
    layers: usize = 1,
    high: usize,
    wide: usize,

    pub fn size(shape: Shape) usize {
        return shape.layers * shape.high * shape.wide;
    }
};
// #endregion shape

// #region graph
/// The place of a result in the graph.
pub const Id = enum(usize) { _ };

/// What was calculated, and from which results.
const Op = union(enum) {
    leaf, // nothing: an input or a weight
    add: [2]Id,
    times: [2]Id,
    dot: [2]Id,
    tanh: Id,
    relu: Id,
    mean: Id,
    level: Id,
    /// log(1 + e^x), the loss a preference pair gets when the model is asked which it prefers.
    softly: Id,
    slide: struct { pictures: Id, filters: Id, shape: Shape, edge: usize },
    pool: struct { pictures: Id, shape: Shape },
    turn: Id,
    soft: Id,
    join: [2]Id,
    spin: struct { of: Id, from: usize },
    cost: struct { scores: Id, answers: []const usize, chances: []f64, from: usize },
};

/// The slow way round is kept so this step can measure it. Everything else uses the fast one.
pub var softmax_once = true;

pub const Graph = struct {
    arena: Allocator,
    nodes: std.ArrayList(struct { grid: Grid, op: Op }) = .empty,

    pub fn at(graph: *const Graph, id: Id) Grid {
        return graph.nodes.items[@backingInt(id)].grid;
    }

    /// Puts an input or a weight into the graph. It isn't copied: the slopes end up in the grid that you passed.
    pub fn leaf(graph: *Graph, grid: Grid) !Id {
        try graph.nodes.append(graph.arena, .{ .grid = grid, .op = .leaf });
        return @fromBackingInt(@intCast(graph.nodes.items.len - 1));
    }

    /// A fixed number.
    pub fn number(graph: *Graph, value: f64) !Id {
        const grid: Grid = try .init(graph.arena, 1, 1);
        grid.values[0] = value;
        return graph.leaf(grid);
    }

    /// An empty result, with a note on where it comes from.
    fn new(graph: *Graph, rows: usize, cols: usize, op: Op) !Id {
        try graph.nodes.append(graph.arena, .{ .grid = try .init(graph.arena, rows, cols), .op = op });
        return @fromBackingInt(@intCast(graph.nodes.items.len - 1));
    }
    // #endregion graph

    // #region forward
    /// Number by number. If `b` has a single row, it's added to each row of `a`.
    pub fn add(graph: *Graph, a: Id, b: Id) !Id {
        const x = graph.at(a);
        const y = graph.at(b);
        std.debug.assert(x.cols == y.cols and (x.rows == y.rows or y.rows == 1));
        const id = try graph.new(x.rows, x.cols, .{ .add = .{ a, b } });
        for (graph.at(id).values, x.values, 0..) |*out, v, i| out.* = v + y.values[i % y.values.len];
        return id;
    }

    /// Number by number, and `b` may have a single row here too.
    pub fn times(graph: *Graph, a: Id, b: Id) !Id {
        const x = graph.at(a);
        const y = graph.at(b);
        std.debug.assert(x.cols == y.cols and (x.rows == y.rows or y.rows == 1));
        const id = try graph.new(x.rows, x.cols, .{ .times = .{ a, b } });
        for (graph.at(id).values, x.values, 0..) |*out, v, i| out.* = v * y.values[i % y.values.len];
        return id;
    }

    /// Row by column: a whole layer at once, for all examples.
    pub fn dot(graph: *Graph, a: Id, b: Id) !Id {
        const x = graph.at(a);
        const y = graph.at(b);
        std.debug.assert(x.cols == y.rows);
        const id = try graph.new(x.rows, y.cols, .{ .dot = .{ a, b } });
        const out = graph.at(id).values;
        for (0..x.rows) |r| for (0..x.cols) |k| {
            const v = x.values[r * x.cols + k];
            if (v == 0) continue; // four of five pixels are empty
            kernels.axpy(out[r * y.cols ..][0..y.cols], y.values[k * y.cols ..][0..y.cols], v);
        };
        return id;
    }

    pub fn tanh(graph: *Graph, a: Id) !Id {
        const x = graph.at(a);
        const id = try graph.new(x.rows, x.cols, .{ .tanh = a });
        for (graph.at(id).values, x.values) |*out, v| out.* = std.math.tanh(v);
        return id;
    }

    /// Everything below 0 becomes 0.
    pub fn relu(graph: *Graph, a: Id) !Id {
        const x = graph.at(a);
        const id = try graph.new(x.rows, x.cols, .{ .relu = a });
        for (graph.at(id).values, x.values) |*out, v| out.* = @max(0, v);
        return id;
    }

    /// The average of all numbers.
    pub fn mean(graph: *Graph, a: Id) !Id {
        const x = graph.at(a);
        const id = try graph.new(1, 1, .{ .mean = a });
        for (x.values) |v| graph.at(id).values[0] += v / @as(f64, @floatFromInt(x.values.len));
        return id;
    }

    // #region level
    /// Moves each row to the mean 0 and the standard deviation 1.
    pub fn level(graph: *Graph, a: Id) !Id {
        const x = graph.at(a);
        const id = try graph.new(x.rows, x.cols, .{ .level = a });
        for (0..x.rows) |r| {
            const row = x.values[r * x.cols ..][0..x.cols];
            const middle, const spread = usual(row);
            for (graph.at(id).values[r * x.cols ..][0..x.cols], row) |*out, v| out.* = (v - middle) / spread;
        }
        return id;
    }
    // #endregion level

    // #region softly
    /// `log(1 + e^x)`, worked out so that a large `x` does not overflow: for big `x` it is `x` plus a vanishing
    /// amount. This is the whole of the preference loss once the four readings are in hand.
    pub fn softly(graph: *Graph, a: Id) !Id {
        const x = graph.at(a);
        const id = try graph.new(x.rows, x.cols, .{ .softly = a });
        for (graph.at(id).values, x.values) |*out, v| {
            out.* = if (v > 30) v else if (v < -30) @exp(v) else @log(1 + @exp(v));
        }
        return id;
    }
    // #endregion softly

    // #region slide
    /// How far a filter of 3 x 3 weights gets in a picture. With `edge` 1, it may stick out by a pixel, and the result is just
    /// as large as the picture.
    pub fn after(shape: Shape, filters: usize, edge: usize) Shape {
        return .{ .layers = filters, .high = shape.high + 2 * edge - 2, .wide = shape.wide + 2 * edge - 2 };
    }

    /// Slides small filters over pictures. Each row of `filters` is one: 9 weights for each layer of the picture, and a bias.
    pub fn slide(graph: *Graph, pictures: Id, filters: Id, shape: Shape, edge: usize) !Id {
        const x = graph.at(pictures);
        const w = graph.at(filters);
        std.debug.assert(x.cols == shape.size() and w.cols == 9 * shape.layers + 1);
        const to = after(shape, w.rows, edge);
        const id = try graph.new(x.rows, to.size(), .{ .slide = .{ .pictures = pictures, .filters = filters, .shape = shape, .edge = edge } });
        const out = graph.at(id).values;
        for (0..w.rows) |f| for (0..x.rows) |r| {
            @memset(out[r * to.size() + f * to.high * to.wide ..][0 .. to.high * to.wide], w.values[f * w.cols + w.cols - 1]);
        };
        var pairs: Pairs = .{ .shape = shape, .to = to, .edge = edge, .examples = x.rows };
        while (pairs.next()) |p| {
            const weight = w.values[p.weight];
            for (0..p.high) |row| {
                for (out[p.to + row * to.wide ..][0..p.wide], x.values[p.from + row * shape.wide ..][0..p.wide]) |*sum, v| sum.* += weight * v;
            }
        }
        return id;
    }
    // #endregion slide

    // #region pool
    /// Of every 2 x 2 numbers, only the largest one stays. The picture gets half as high and half as wide.
    pub fn pool(graph: *Graph, pictures: Id, shape: Shape) !Id {
        const x = graph.at(pictures);
        std.debug.assert(x.cols == shape.size());
        const to: Shape = .{ .layers = shape.layers, .high = shape.high / 2, .wide = shape.wide / 2 };
        const id = try graph.new(x.rows, to.size(), .{ .pool = .{ .pictures = pictures, .shape = shape } });
        for (graph.at(id).values, 0..) |*out, i| out.* = x.values[largest(x, shape, i)];
        return id;
    }

    /// Where the largest of the four numbers for the result `i` is.
    fn largest(x: Grid, shape: Shape, i: usize) usize {
        const high = shape.high / 2;
        const wide = shape.wide / 2;
        const layer = i / (high * wide); // counted over all examples
        const corner = layer * shape.high * shape.wide + 2 * (i / wide % high) * shape.wide + 2 * (i % wide);
        var best = corner;
        for ([_]usize{ corner + 1, corner + shape.wide, corner + shape.wide + 1 }) |other| {
            if (x.values[other] > x.values[best]) best = other;
        }
        return best;
    }
    // #endregion pool

    // #region turn
    /// Rows become columns, and columns rows.
    pub fn turn(graph: *Graph, a: Id) !Id {
        const x = graph.at(a);
        const id = try graph.new(x.cols, x.rows, .{ .turn = a });
        for (graph.at(id).values, 0..) |*out, i| out.* = x.values[i % x.rows * x.cols + i / x.rows];
        return id;
    }
    // #endregion turn

    // #region soft
    /// Softmax for each row: shares that add up to 1. Row 0 may only use the first score, row 1 the first two, and so on. The
    /// others get 0, so no word can look at a later one.
    pub fn soft(graph: *Graph, a: Id) !Id {
        return graph.softFrom(a, 0);
    }

    /// The same, for rows that do not start at the beginning. A word only ever looks back, and which words are
    /// behind it depends on where it stands: row `r` here is the word at `from + r`, so it sees that many and itself.
    /// A cache needs this for the same reason it needs `spinFrom`: one row on its own still knows its place.
    pub fn softFrom(graph: *Graph, a: Id, from: usize) !Id {
        const x = graph.at(a);
        const id = try graph.new(x.rows, x.cols, .{ .soft = a });
        for (0..x.rows) |r| {
            const seen = x.values[r * x.cols ..][0..@min(from + r + 1, x.cols)];
            const most = std.mem.max(f64, seen); // so that no power gets too large
            var sum: f64 = 0;
            for (seen) |score| sum += @exp(score - most);
            for (graph.at(id).values[r * x.cols ..][0..seen.len], seen) |*out, score| out.* = @exp(score - most) / sum;
        }
        return id;
    }
    // #endregion soft

    // #region join
    /// Puts the rows of `b` behind the rows of `a`.
    pub fn join(graph: *Graph, a: Id, b: Id) !Id {
        const x = graph.at(a);
        const y = graph.at(b);
        std.debug.assert(x.rows == y.rows);
        const id = try graph.new(x.rows, x.cols + y.cols, .{ .join = .{ a, b } });
        for (0..x.rows) |r| {
            const row = graph.at(id).values[r * (x.cols + y.cols) ..][0 .. x.cols + y.cols];
            @memcpy(row[0..x.cols], x.values[r * x.cols ..][0..x.cols]);
            @memcpy(row[x.cols..], y.values[r * y.cols ..][0..y.cols]);
        }
        return id;
    }
    // #endregion join

    // #region spin
    /// Takes the numbers of a row in pairs, as arrows, and turns them. The further down the row, the further it's turned.
    pub fn spin(graph: *Graph, a: Id) !Id {
        return graph.spinFrom(a, 0);
    }

    /// The same, for rows that do not start at the beginning. A cache holds words already turned by where they were,
    /// so when the next word arrives on its own it still has to be turned by `from`, not by 0.
    pub fn spinFrom(graph: *Graph, a: Id, from: usize) !Id {
        const x = graph.at(a);
        const id = try graph.new(x.rows, x.cols, .{ .spin = .{ .of = a, .from = from } });
        turnPairs(x, x.values, graph.at(id).values, 1, from);
        return id;
    }

    /// The first pair turns by a whole radian at each step, and each further one more slowly.
    pub fn angle(row: usize, pair: usize, pairs: usize) f64 {
        const slower = std.math.pow(f64, 100, -@as(f64, @floatFromInt(pair)) / @as(f64, @floatFromInt(pairs)));
        return slower * @as(f64, @floatFromInt(row));
    }

    fn turnPairs(shape: Grid, values: []const f64, to: []f64, way: f64, from: usize) void {
        for (0..shape.rows) |r| for (0..shape.cols / 2) |pair| {
            const by = way * angle(from + r, pair, shape.cols / 2);
            const first = r * shape.cols + 2 * pair;
            to[first] += @cos(by) * values[first] - @sin(by) * values[first + 1];
            to[first + 1] += @sin(by) * values[first] + @cos(by) * values[first + 1];
        };
    }
    // #endregion spin

    /// Softmax, and then the average of -ln p. Each row has the scores of one example, and `answers` says which one is right.
    pub fn cost(graph: *Graph, scores: Id, answers: []const usize) !Id {
        return graph.costFrom(scores, answers, 0);
    }

    /// The same, scoring only the rows from `from` on.
    ///
    /// Fine-tuning reads an instruction and an answer as one text, but the instruction is given, not written: asking
    /// the model to predict it teaches it to make up questions. Those rows are still read — a word after `from` can
    /// look back at every word of the instruction — they just do not count towards the loss, and no slope comes back
    /// through them.
    pub fn costFrom(graph: *Graph, scores: Id, answers: []const usize, from: usize) !Id {
        const x = graph.at(scores);
        std.debug.assert(x.rows == answers.len);
        std.debug.assert(from < x.rows);
        // Every word's share of each row, worked out once here and read again on the way back.
        const chances = try graph.arena.alloc(f64, x.values.len);
        const id = try graph.new(1, 1, .{ .cost = .{ .scores = scores, .answers = answers, .chances = chances, .from = from } });
        const scored: f64 = @floatFromInt(x.rows - from);
        for (answers[from..], from..) |answer, r| {
            shares(x.values[r * x.cols ..][0..x.cols], chances[r * x.cols ..][0..x.cols]);
            graph.at(id).values[0] -= @log(chances[r * x.cols + answer]) / scored;
        }
        return id;
    }
    // #endregion forward

    // #region backward
    /// From the last result back to the first. When a node's turn comes, all that use it have already added their share.
    pub fn backward(graph: *Graph, last: Id) void {
        graph.at(last).slopes[0] = 1;
        var i = @backingInt(last) + 1;
        while (i > 0) {
            i -= 1;
            const node = graph.nodes.items[i];
            const out = node.grid;
            op: switch (node.op) {
                .leaf => {},
                .add => |of| {
                    const x = graph.at(of[0]);
                    const y = graph.at(of[1]);
                    for (out.slopes, x.slopes, 0..) |s, *a, k| {
                        a.* += s;
                        y.slopes[k % y.slopes.len] += s;
                    }
                },
                .times => |of| {
                    const x = graph.at(of[0]);
                    const y = graph.at(of[1]);
                    for (out.slopes, 0..) |s, k| {
                        const other = k % y.values.len;
                        x.slopes[k] += s * y.values[other];
                        y.slopes[other] += s * x.values[k];
                    }
                },
                // #region dot-back
                .dot => |of| {
                    const x = graph.at(of[0]);
                    const y = graph.at(of[1]);
                    for (0..x.rows) |r| {
                        const s = out.slopes[r * y.cols ..][0..y.cols];
                        for (0..x.cols) |k| {
                            const v = x.values[r * x.cols + k];
                            if (v != 0) kernels.axpy(y.slopes[k * y.cols ..][0..y.cols], s, v);
                            if (x.slopes.len > 0) x.slopes[r * x.cols + k] += kernels.inner(y.values[k * y.cols ..][0..y.cols], s);
                        }
                    }
                },
                // #endregion dot-back
                .tanh => |of| for (graph.at(of).slopes, out.slopes, out.values) |*a, s, v| {
                    a.* += s * (1 - v * v);
                },
                .relu => |of| for (graph.at(of).slopes, out.slopes, out.values) |*a, s, v| {
                    if (v > 0) a.* += s;
                },
                .mean => |of| {
                    const x = graph.at(of);
                    for (x.slopes) |*a| a.* += out.slopes[0] / @as(f64, @floatFromInt(x.slopes.len));
                },
                // #region level-back
                .level => |of| {
                    const x = graph.at(of);
                    for (0..x.rows) |r| {
                        const from = r * x.cols;
                        const count: f64 = @floatFromInt(x.cols);
                        _, const spread = usual(x.values[from..][0..x.cols]);
                        // Moving all numbers together changes nothing, and neither does stretching them. So those two parts of the
                        // slopes are taken away.
                        var together: f64 = 0;
                        var stretch: f64 = 0;
                        for (out.slopes[from..][0..x.cols], out.values[from..][0..x.cols]) |s, v| {
                            together += s / count;
                            stretch += s * v / count;
                        }
                        for (x.slopes[from..][0..x.cols], out.slopes[from..][0..x.cols], out.values[from..][0..x.cols]) |*a, s, v| {
                            a.* += (s - together - stretch * v) / spread;
                        }
                    }
                },
                // #endregion level-back
                .softly => |of| {
                    // d/dx log(1 + e^x) is the logistic curve, which is safe to work out at any size of x.
                    const x = graph.at(of);
                    for (out.slopes, x.values, x.slopes) |s, v, *slope| {
                        slope.* += s * (if (v > 30) @as(f64, 1) else 1 / (1 + @exp(-v)));
                    }
                },
                // #region slide-back
                .slide => |of| {
                    const x = graph.at(of.pictures);
                    const w = graph.at(of.filters);
                    const to = after(of.shape, w.rows, of.edge);
                    for (out.slopes, 0..) |s, k| w.slopes[k % to.size() / (to.high * to.wide) * w.cols + w.cols - 1] += s;
                    var pairs: Pairs = .{ .shape = of.shape, .to = to, .edge = of.edge, .examples = x.rows };
                    while (pairs.next()) |p| {
                        const weight = w.values[p.weight];
                        for (0..p.high) |row| {
                            const from = p.from + row * of.shape.wide;
                            const slopes = out.slopes[p.to + row * to.wide ..][0..p.wide];
                            w.slopes[p.weight] += products(slopes, x.values[from..][0..p.wide]);
                            if (x.slopes.len > 0) for (x.slopes[from..][0..p.wide], slopes) |*a, s| {
                                a.* += weight * s;
                            };
                        }
                    }
                },
                // #endregion slide-back
                .pool => |of| {
                    const x = graph.at(of.pictures);
                    for (out.slopes, 0..) |s, k| x.slopes[largest(x, of.shape, k)] += s;
                },
                .turn => |of| {
                    const x = graph.at(of);
                    for (out.slopes, 0..) |s, k| x.slopes[k % x.rows * x.cols + k / x.rows] += s;
                },
                // #region soft-back
                .soft => |of| {
                    const x = graph.at(of);
                    for (0..x.rows) |r| {
                        const from = r * x.cols;
                        // If one share grows, the others shrink. So only what's above the average counts.
                        const average = products(out.slopes[from..][0..x.cols], out.values[from..][0..x.cols]);
                        for (x.slopes[from..][0..x.cols], out.slopes[from..][0..x.cols], out.values[from..][0..x.cols]) |*a, s, p| {
                            a.* += p * (s - average);
                        }
                    }
                },
                // #endregion soft-back
                .join => |of| {
                    const x = graph.at(of[0]);
                    const y = graph.at(of[1]);
                    for (0..x.rows) |r| {
                        const row = out.slopes[r * out.cols ..][0..out.cols];
                        for (x.slopes[r * x.cols ..][0..x.cols], row[0..x.cols]) |*a, s| a.* += s;
                        for (y.slopes[r * y.cols ..][0..y.cols], row[x.cols..]) |*a, s| a.* += s;
                    }
                },
                .spin => |it| turnPairs(out, out.slopes, graph.at(it.of).slopes, -1, it.from), // the slopes are turned back
                // #region cost-back
                .cost => |of| {
                    const x = graph.at(of.scores);
                    // Only the scored rows count, and only they send a slope back: the rows before `from` were read
                    // but not asked about, so nothing about them is right or wrong.
                    const each = out.slopes[0] / @as(f64, @floatFromInt(x.rows - of.from));
                    if (!softmax_once) {
                        // How this step found it. `share` works out the whole row to answer about one word, so asking it
                        // for every word in turn does the row over again 2,048 times.
                        for (of.answers[of.from..], of.from..) |answer, r| {
                            const row = x.values[r * x.cols ..][0..x.cols];
                            for (x.slopes[r * x.cols ..][0..x.cols], 0..) |*a, c| {
                                a.* += each * (share(row, c) - @as(f64, if (c == answer) 1 else 0));
                            }
                        }
                        break :op;
                    }
                    for (of.answers[of.from..], of.from..) |answer, r| {
                        const chances = of.chances[r * x.cols ..][0..x.cols];
                        for (x.slopes[r * x.cols ..][0..x.cols], chances) |*a, chance| a.* += each * chance;
                        x.slopes[r * x.cols + answer] -= each;
                    }
                },
                // #endregion cost-back
            }
        }
    }
    // #endregion backward
};

// #region pairs
/// Which numbers a filter brings together. Instead of moving all nine weights from place to place, take one weight at a time: it
/// meets nearly the whole picture, only moved by a pixel. So the numbers lie side by side, and that's fast.
const Pairs = struct {
    shape: Shape,
    to: Shape,
    edge: usize,
    examples: usize,
    i: usize = 0,

    /// One weight, and where its first row begins in the picture and in the result.
    const Pair = struct { weight: usize, from: usize, to: usize, high: usize, wide: usize };

    fn next(pairs: *Pairs) ?Pair {
        const shape = pairs.shape;
        const to = pairs.to;
        const spot = pairs.i % 9; // of the 3 x 3 weights
        const layer = pairs.i / 9 % shape.layers;
        const filter = pairs.i / 9 / shape.layers % to.layers;
        const example = pairs.i / 9 / shape.layers / to.layers;
        if (example == pairs.examples) return null;
        pairs.i += 1;
        // The first and the last place where this weight is still inside of the picture.
        const top = pairs.edge -| spot / 3;
        const left = pairs.edge -| spot % 3;
        return .{
            .weight = filter * (9 * shape.layers + 1) + 9 * layer + spot,
            .from = example * shape.size() + (layer * shape.high + top + spot / 3 - pairs.edge) * shape.wide + left + spot % 3 - pairs.edge,
            .to = example * to.size() + (filter * to.high + top) * to.wide + left,
            .high = @min(to.high, shape.high + pairs.edge - spot / 3) - top,
            .wide = @min(to.wide, shape.wide + pairs.edge - spot % 3) - left,
        };
    }
};
// #endregion pairs

/// The sum of all products. The order of the additions doesn't matter here, and so the processor may do several at once.
fn products(a: []const f64, b: []const f64) f64 {
    @setFloatMode(.optimized);
    var sum: f64 = 0;
    for (a, b) |x, y| sum += x * y;
    return sum;
}

/// The mean and the standard deviation of a row. The tiny bit is for rows whose numbers are all the same.
fn usual(row: []const f64) [2]f64 {
    const count: f64 = @floatFromInt(row.len);
    var middle: f64 = 0;
    for (row) |v| middle += v / count;
    var square: f64 = 1e-10;
    for (row) |v| square += (v - middle) * (v - middle) / count;
    return .{ middle, @sqrt(square) };
}

// #region shares
/// Softmax for a whole row at once: each score's share of the total. Asking `share` for one score at a time does the
/// same work over again for every score, which costs nothing with 24 words and a great deal with 2,048.
pub fn shares(scores: []const f64, out: []f64) void {
    var most = -std.math.inf(f64);
    for (scores) |score| most = @max(most, score);
    var sum: f64 = 0;
    for (scores, out) |score, *chance| {
        chance.* = @exp(score - most);
        sum += chance.*;
    }
    for (out) |*chance| chance.* /= sum;
}

// #endregion shares

// #region share
/// Softmax for one of the scores.
pub fn share(scores: []const f64, which: usize) f64 {
    var sum: f64 = 0;
    for (scores) |score| sum += @exp(score - scores[which]);
    return 1 / sum;
}
// #endregion share

// #region test
test "one neuron, with the numbers worked out by hand" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var graph: Graph = .{ .arena = arena.allocator() };
    const x = try graph.number(2);
    const w = try graph.number(0.5);
    const b = try graph.number(-0.4);
    const a = try graph.tanh(try graph.add(try graph.times(w, x), b));
    const off = try graph.add(a, try graph.number(-1));
    const loss = try graph.times(off, off);
    graph.backward(loss);
    try std.testing.expectApproxEqAbs(@as(f64, 0.214), graph.at(loss).values[0], 1e-3);
    try std.testing.expectApproxEqAbs(@as(f64, -1.318), graph.at(w).slopes[0], 1e-3);
    try std.testing.expectApproxEqAbs(@as(f64, -0.659), graph.at(b).slopes[0], 1e-3);
}

test "a number that's used twice collects both slopes" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var graph: Graph = .{ .arena = arena.allocator() };
    const x = try graph.number(3);
    const y = try graph.add(try graph.times(x, x), x); // x² + x
    graph.backward(y);
    try std.testing.expectEqual(12, graph.at(y).values[0]);
    try std.testing.expectEqual(7, graph.at(x).slopes[0]); // 2x + 1
}

test "every row ends up at the mean 0 and the deviation 1" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var graph: Graph = .{ .arena = arena.allocator() };
    const grid: Grid = try .init(arena.allocator(), 2, 4);
    @memcpy(grid.values, &[_]f64{ 1, 2, 3, 6, 100, 200, 300, 600 });
    const level = graph.at(try graph.level(try graph.leaf(grid)));
    // The second row is the first one times 100, and after that you can't tell them apart.
    for (level.values[0..4], level.values[4..]) |a, b| try std.testing.expectApproxEqAbs(a, b, 1e-9);
    const middle, const spread = usual(level.values[0..4]);
    try std.testing.expectApproxEqAbs(@as(f64, 0), middle, 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 1), spread, 1e-9);
}

test "inputs without slopes change nothing for the weights" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var found: [2][]f64 = undefined;
    for (&found, [_]bool{ false, true }) |*slopes, fixed| {
        const inputs: Grid = if (fixed) try .fixed(arena.allocator(), 2, 3) else try .init(arena.allocator(), 2, 3);
        @memcpy(inputs.values, &[_]f64{ 0, 0.5, 1, 0, 0, -2 });
        const weights: Grid = try .init(arena.allocator(), 3, 2);
        @memcpy(weights.values, &[_]f64{ 1, 2, 3, 4, 5, 6 });
        var graph: Graph = .{ .arena = arena.allocator() };
        graph.backward(try graph.cost(try graph.dot(try graph.leaf(inputs), try graph.leaf(weights)), &.{ 0, 1 }));
        slopes.* = weights.slopes;
    }
    try std.testing.expectEqualSlices(f64, found[0], found[1]);
}

test "a filter that finds edges, worked out by hand" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var graph: Graph = .{ .arena = arena.allocator() };
    // Dark on the left, bright on the right.
    const picture: Grid = try .fixed(arena.allocator(), 1, 20);
    for (picture.values, 0..) |*v, i| v.* = if (i % 5 >= 2) 1 else 0;
    const filter: Grid = try .init(arena.allocator(), 1, 10);
    @memcpy(filter.values, &[_]f64{ -1, 0, 1, -1, 0, 1, -1, 0, 1, 0.5 });
    const shape: Shape = .{ .high = 4, .wide = 5 };
    const x = try graph.leaf(picture);
    const w = try graph.leaf(filter);
    const small = graph.at(try graph.slide(x, w, shape, 0));
    try std.testing.expectEqualSlices(f64, &.{ 3.5, 3.5, 0.5, 3.5, 3.5, 0.5 }, small.values);
    // With an edge, there's nothing outside of the picture. In the corners, only four of the nine weights are inside.
    const large = graph.at(try graph.slide(x, w, shape, 1));
    try std.testing.expectEqualSlices(f64, &.{ 0.5, 2.5, 2.5, 0.5, -1.5 }, large.values[0..5]);
    try std.testing.expectEqualSlices(f64, &.{ 0.5, 3.5, 3.5, 0.5, -2.5 }, large.values[5..10]);
}

test "the largest of every four" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var graph: Graph = .{ .arena = arena.allocator() };
    const picture: Grid = try .init(arena.allocator(), 1, 16);
    @memcpy(picture.values, &[_]f64{ 1, 2, 0, 0, 3, 4, 0, 9, 5, 0, 1, 1, 0, 0, 1, 8 });
    const small = graph.at(try graph.pool(try graph.leaf(picture), .{ .high = 4, .wide = 4 }));
    try std.testing.expectEqualSlices(f64, &.{ 4, 9, 5, 8 }, small.values);
}

/// Two layers of pictures, two rounds of filters with and without an edge, and pooling.
fn vision(graph: *Graph, x: Grid, first: Grid, second: Grid) !Id {
    const shape: Shape = .{ .layers = 2, .high = 4, .wide = 5 };
    const a = try graph.tanh(try graph.slide(try graph.leaf(x), try graph.leaf(first), shape, 1));
    const b = try graph.slide(a, try graph.leaf(second), Graph.after(shape, 3, 1), 0);
    return graph.cost(try graph.pool(b, .{ .layers = 4, .high = 2, .wide = 3 }), &.{ 3, 0 });
}

test "the slopes of filters agree with the measured ones" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(24);
    const grids = [_]Grid{ try .init(arena.allocator(), 2, 40), try .init(arena.allocator(), 3, 19), try .init(arena.allocator(), 4, 28) };
    for (grids) |grid| for (grid.values) |*value| {
        value.* = prng.random().floatNorm(f64);
    };
    var graph: Graph = .{ .arena = arena.allocator() };
    graph.backward(try vision(&graph, grids[0], grids[1], grids[2]));
    const h = 1e-5;
    for (grids) |grid| for (grid.values, grid.slopes) |*value, slope| {
        const before = value.*;
        var sides: [2]f64 = undefined;
        for (&sides, [_]f64{ before + h, before - h }) |*side, moved| {
            value.* = moved;
            var again: Graph = .{ .arena = arena.allocator() };
            side.* = again.at(try vision(&again, grids[0], grids[1], grids[2])).values[0];
        }
        value.* = before;
        try std.testing.expectApproxEqAbs((sides[0] - sides[1]) / (2 * h), slope, 1e-7);
    };
}

// #region soft-test
test "each row gives out shares, and only to what came before" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var graph: Graph = .{ .arena = arena.allocator() };
    const grid: Grid = try .init(arena.allocator(), 3, 3);
    @memcpy(grid.values, &[_]f64{ 5, 9, 9, 1, 1, 9, 2, 1, 0 });
    const each = graph.at(try graph.soft(try graph.leaf(grid))).values;
    for (each, [_]f64{ 1, 0, 0, 0.5, 0.5, 0, 0.665, 0.245, 0.090 }) |found, right| try std.testing.expectApproxEqAbs(right, found, 1e-3);
}
// #endregion soft-test

/// Something of everything: two layers with both bends, and a loss made of two parts.
fn mixture(graph: *Graph, x: Grid, w: Grid, b: Grid, v: Grid) !Id {
    const inputs = try graph.leaf(x);
    const hidden = try graph.tanh(try graph.add(try graph.dot(inputs, try graph.leaf(w)), try graph.leaf(b)));
    const scaled = try graph.times(try graph.level(hidden), try graph.leaf(b));
    const scores = try graph.dot(try graph.relu(scaled), try graph.leaf(v));
    const seen = try graph.dot(try graph.soft(try graph.dot(hidden, try graph.turn(scaled))), hidden);
    const both = try graph.join(try graph.spin(hidden), seen);
    return graph.add(try graph.cost(scores, &.{ 0, 1, 1 }), try graph.mean(try graph.times(both, both)));
}

test "every slope agrees with the measured one" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(3);
    const grids = [_]Grid{
        try .init(arena.allocator(), 3, 2),
        try .init(arena.allocator(), 2, 4),
        try .init(arena.allocator(), 1, 4),
        try .init(arena.allocator(), 4, 2),
    };
    for (grids) |grid| for (grid.values) |*value| {
        value.* = prng.random().floatNorm(f64);
    };
    var graph: Graph = .{ .arena = arena.allocator() };
    graph.backward(try mixture(&graph, grids[0], grids[1], grids[2], grids[3]));
    const h = 1e-5;
    for (grids) |grid| for (grid.values, grid.slopes) |*value, slope| {
        const before = value.*;
        var sides: [2]f64 = undefined;
        for (&sides, [_]f64{ before + h, before - h }) |*side, moved| {
            value.* = moved;
            var again: Graph = .{ .arena = arena.allocator() };
            side.* = again.at(try mixture(&again, grids[0], grids[1], grids[2], grids[3])).values[0];
        }
        value.* = before;
        try std.testing.expectApproxEqAbs((sides[0] - sides[1]) / (2 * h), slope, 1e-7);
    };
}
// #endregion test
