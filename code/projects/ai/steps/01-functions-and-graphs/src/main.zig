//! ai: artificial intelligence from the ground up. Step 1: functions and their graphs.
//! `zig build run` prints numbers and four graphs. `zig build run -- walk`, `stairs`, `grow`, `undo` and `rule` move
//! until you press Ctrl+C.

const std = @import("std");
const functions = @import("functions.zig");
const Plot = @import("plot.zig").Plot;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, walk, stairs, grow, undo, rule };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("walk, stairs, grow, undo or rule\n");
    switch (mode) {
        .all => try all(out),
        .walk => try walk(init.io, out),
        .stairs => try stairs(init.io, out),
        .grow => try grow(init.io, out),
        .undo => try undo(init.io, out),
        .rule => try rule(init.io, out),
    }
}

// #region graphs
fn line(x: f64) f64 {
    return functions.line(x, 2, 1);
}
fn power(x: f64) f64 {
    return @exp(x);
}

const Graph = struct { name: []const u8, function: *const fn (f64) f64 };
const graphs = [_]Graph{
    .{ .name = "y = 2x + 1", .function = line },
    .{ .name = "y = x^2", .function = functions.square },
    .{ .name = "y = e^x", .function = power },
    .{ .name = "y = ln x", .function = functions.ln },
};
// #endregion graphs

fn all(out: *std.Io.Writer) !void {
    // #region table
    try out.writeAll("  x   2x + 1    x^2      e^x     ln x\n");
    for ([_]f64{ -2, -1, 0, 1, 2, 3 }) |x| {
        try out.print("{d:>3} {d:>8} {d:>6} {d:>8.3} {d:>8.3}\n", .{
            x, line(x), functions.square(x), power(x), functions.ln(x),
        });
    }
    // #endregion table
    for (graphs) |graph| {
        var plot: Plot = .init(.{});
        plot.graph(graph.function, '*');
        try out.print("\n{s}\n", .{graph.name});
        try plot.write(out);
    }

    // #region growing
    try out.writeAll("\nparts    1 has become\n");
    for ([_]u32{ 1, 2, 4, 12, 365, 1_000_000 }) |parts| {
        try out.print("{d:>7}  {d:.6}\n", .{ parts, functions.grow(1, parts) });
    }
    // #endregion growing

    // #region product
    // The chance to get every one of 200 words right, if each one is a coin toss.
    var product: f32 = 1;
    var sum: f32 = 0;
    for (0..200) |_| {
        product *= 0.5;
        sum += @log(@as(f32, 0.5));
    }
    try out.print("\n200 times 0.5, multiplied: {d}\ntheir logarithms, added:   {d:.2}\n", .{ product, sum });
    // #endregion product
}

// #region walk
/// A point goes along each graph, one after the other.
fn walk(io: std.Io, out: *std.Io.Writer) !void {
    try out.writeAll("\x1b[2J");
    while (true) for (graphs) |graph| {
        for (0..97) |i| {
            const x = -4 + @as(f64, @floatFromInt(i)) / 12;
            const y = graph.function(x);
            var plot: Plot = .init(.{});
            plot.graph(graph.function, '*');
            plot.dot(x, y, 'O');
            try out.print("\x1b[H{s}\x1b[K\n", .{graph.name});
            try show(out, plot);
            try out.print("x {d:>6.2}   y {d:>6.2}\x1b[K\n", .{ x, y });
            try pause(io, out, 50);
        }
    };
}
// #endregion walk

// #region stairs
/// Lines from steep to level to falling, each with its stairs: one to the right, and then w up.
fn stairs(io: std.Io, out: *std.Io.Writer) !void {
    try out.writeAll("\x1b[2J");
    while (true) for ([_]f64{ 2, 1, 0.5, 0, -1 }) |w| {
        for (0..8 * 8 + 1) |done| {
            var plot: Plot = .init(.{});
            for (0..8 * 48 + 1) |i| {
                const x = -4 + @as(f64, @floatFromInt(i)) / 48;
                plot.dot(x, functions.line(x, w, 1), '.');
            }
            // Each step is 64 dots: first those to the right, then those up.
            for (0..8 * done) |i| {
                const steps = @as(f64, @floatFromInt(i)) / 64;
                const start = -4 + @floor(steps);
                const part = 2 * (steps - @floor(steps));
                plot.dot(start + @min(part, 1), functions.line(start, w, 1) + w * @max(part - 1, 0), '*');
            }
            try out.print("\x1b[Hy = {d}x + 1: one to the right is {d} up\x1b[K\n", .{ w, w });
            try show(out, plot);
            try pause(io, out, 50);
        }
        try pause(io, out, 1000);
    };
}
// #endregion stairs

// #region grow
/// The same growth in 1 part, in 2, in 3 and so on, and the curve it gets close to.
fn grow(io: std.Io, out: *std.Io.Writer) !void {
    try out.writeAll("\x1b[2J");
    while (true) for (1..41) |n| {
        const parts: u32 = @intCast(n);
        var plot: Plot = .init(.{ .left = 0, .right = 2, .low = 0, .high = 8 });
        plot.graph(power, '.');
        // Two rounds of growing, side by side, and the straight line from each amount to the next.
        for (0..2 * 480 + 1) |i| {
            const x = @as(f64, @floatFromInt(i)) / 480;
            const wide = 1 / @as(f64, @floatFromInt(parts));
            const done = @floor(x / wide + 1e-9);
            const amount = std.math.pow(f64, 1 + wide, done);
            plot.dot(x, amount + amount * (x - done * wide), '*');
        }
        try out.print("\x1b[H{d} parts: after 1 there are {d:.4}, and after 2 there are {d:.4}\x1b[K\n", .{
            parts, functions.grow(1, parts), functions.grow(2, 2 * parts),
        });
        try show(out, plot);
        try pause(io, out, if (n < 5) 1000 else 150);
    };
}
// #endregion grow

// #region undo
/// From x up to e^x, over to the diagonal, and down the graph of ln to the x it began with.
fn undo(io: std.Io, out: *std.Io.Writer) !void {
    try out.writeAll("\x1b[2J");
    var time: f64 = 0;
    while (true) : (time += 0.02) {
        const x = 1.35 * @sin(time);
        const y = power(x);
        var plot: Plot = .init(.{});
        for (0..97) |i| {
            const at = -4 + @as(f64, @floatFromInt(i)) / 12;
            plot.dot(at, at, '.');
        }
        plot.graph(power, 'e');
        plot.graph(functions.ln, 'l');
        plot.dot(x, y, 'O');
        plot.dot(y, functions.ln(y), 'O');
        try out.writeAll("\x1b[H");
        try show(out, plot);
        try out.print("x {d:>6.3}   e^x {d:>6.3}   ln of that {d:>6.3}\x1b[K\n", .{ x, y, functions.ln(y) });
        try pause(io, out, 50);
    }
}
// #endregion undo

// #region rule
/// Where a number is on a ruler whose marks are at their logarithms.
fn mark(number: usize) usize {
    return @intFromFloat(@round(12 * functions.ln(@floatFromInt(number))));
}

/// Two such rulers. The lower one slides, so that its 1 is under 1, 2, 3 and so on up to 5.
fn rule(io: std.Io, out: *std.Io.Writer) !void {
    var ruler: [49]u8 = @splat(' ');
    for ([_]usize{ 1, 2, 3, 4, 5, 6, 8, 10, 15, 20, 30, 40, 50 }) |number| {
        var digits: [2]u8 = undefined;
        const text = std.fmt.bufPrint(&digits, "{d}", .{number}) catch unreachable; // at most 50
        @memcpy(ruler[mark(number)..][0..text.len], text);
    }
    try out.writeAll("\x1b[2J");
    while (true) for (1..6) |a| {
        const goal = mark(a);
        const from = if (a == 1) goal else mark(a - 1);
        for (from..goal + 1) |shift| {
            try out.print("\x1b[H{s}\x1b[K\n", .{ruler});
            try out.splatByteAll(' ', shift);
            try out.print("{s}\x1b[K\n\x1b[J\n", .{ruler});
            if (shift == goal) for ([_]usize{ 2, 3, 4 }) |b| try out.print("over {d}: {d} x {d} = {d}\x1b[K\n", .{ b, a, b, a * b });
            try pause(io, out, 60);
        }
        try pause(io, out, 2000);
    };
}
// #endregion rule

/// The plot over the last one: each line clears what's left of the old one.
fn show(out: *std.Io.Writer, plot: Plot) !void {
    for (plot.cells) |cells| try out.print("{s}\x1b[K\n", .{&cells});
}

fn pause(io: std.Io, out: *std.Io.Writer, milliseconds: i64) !void {
    try out.flush();
    try io.sleep(.fromMilliseconds(milliseconds), .awake);
}

test {
    _ = functions;
    _ = @import("plot.zig");
}
