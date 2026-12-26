//! A small neural network that learns a picture: ask it for a place, and it answers with a colour.

const std = @import("std");
const Color = @import("color.zig").Color;
const Picture = @import("picture.zig").Picture;

// #region net
/// What the network gets for a place: how far right and down, as waves of four lengths, and a 1 at the end.
const inputs = 17;
const between = 48;
const In = @Vector(inputs, f32);
const Between = @Vector(between + 1, f32);

fn inputFor(x: f32, y: f32) In {
    var in: [inputs]f32 = @splat(1);
    for (0..4) |i| {
        const k = std.math.pi * @as(f32, @floatFromInt(@as(u8, 1) << @intCast(i))) / 2;
        for ([_]f32{ @sin(k * x), @cos(k * x), @sin(k * y), @cos(k * y) }, 0..) |wave, j| in[4 * i + j] = wave;
    }
    return in;
}

pub const Painter = struct {
    first: [between]In,
    second: [3]Between,

    pub fn init(random: std.Random) Painter {
        var painter: Painter = undefined;
        for (&painter.first) |*weights| weights.* = chance(inputs, random, 0.3);
        for (&painter.second) |*weights| weights.* = chance(between + 1, random, 0.05);
        return painter;
    }

    fn chance(comptime count: usize, random: std.Random, size: f32) [count]f32 {
        var weights: [count]f32 = undefined;
        for (&weights) |*w| w.* = size * random.floatNorm(f32);
        return weights;
    }

    /// Red, green and blue from 0 to 1, and what the neurons between said.
    fn forward(painter: Painter, in: In) struct { [3]f32, Between } {
        var middle: [between + 1]f32 = @splat(1);
        for (painter.first, middle[0..between]) |weights, *m| m.* = std.math.tanh(@reduce(.Add, weights * in));
        var answer: [3]f32 = undefined;
        for (&answer, painter.second) |*a, weights| a.* = @reduce(.Add, weights * middle);
        return .{ answer, middle };
    }

    /// One pixel: ask, compare, and turn every weight a little the right way. Returns how wrong it was.
    pub fn learn(painter: *Painter, x: f32, y: f32, right: [3]f32, rate: f32) f32 {
        const in = inputFor(x, y);
        const answer, const middle = painter.forward(in);
        var wrong: f32 = 0;
        // How each neuron between should change. Collected first, with the weights as they were.
        var back: Between = @splat(0);
        for (&painter.second, answer, right) |*weights, a, r| {
            const off = a - r;
            wrong += off * off / 3;
            back += @as(Between, @splat(off)) * weights.*;
            weights.* -= @as(Between, @splat(rate * off)) * middle;
        }
        const one: Between = @splat(1);
        const slopes: [between + 1]f32 = back * (one - middle * middle); // tanh's own slope
        for (&painter.first, slopes[0..between]) |*weights, slope| {
            weights.* -= @as(In, @splat(rate * slope)) * in;
        }
        return wrong;
    }

    /// The whole picture, as the network sees it now.
    pub fn paint(painter: Painter, picture: Picture) void {
        for (picture.colors, 0..) |*color, i| {
            const x, const y = place(picture, i);
            const answer, _ = painter.forward(inputFor(x, y));
            color.* = .{ .r = number(answer[0]), .g = number(answer[1]), .b = number(answer[2]) };
        }
    }

    fn number(part: f32) u8 {
        return @intFromFloat(@round(255 * std.math.clamp(part, 0, 1)));
    }
};

/// Pixel `i`, from -1 to 1 both ways.
fn place(picture: Picture, i: usize) [2]f32 {
    const x: f32 = @floatFromInt(i % picture.width);
    const y: f32 = @floatFromInt(i / picture.width);
    const wide: f32 = @floatFromInt(picture.width);
    const high: f32 = @floatFromInt(picture.height);
    return .{ 2 * (x + 0.5) / wide - 1, 2 * (y + 0.5) / high - 1 };
}
// #endregion net

// #region lesson
/// Goes through all pixels of a picture, in another order each round.
pub const Lesson = struct {
    goal: Picture,
    order: []u32,
    random: std.Random,
    at: usize = 0,
    sum: f32 = 0,

    pub fn init(gpa: std.mem.Allocator, goal: Picture, random: std.Random) !Lesson {
        const order = try gpa.alloc(u32, goal.colors.len);
        for (order, 0..) |*o, i| o.* = @intCast(i);
        return .{ .goal = goal, .order = order, .random = random };
    }

    pub fn deinit(lesson: Lesson, gpa: std.mem.Allocator) void {
        gpa.free(lesson.order);
    }

    /// One pixel. At the end of a round, how wrong it was on average, and otherwise null.
    pub fn step(lesson: *Lesson, painter: *Painter, rate: f32) ?f32 {
        if (lesson.at == 0) lesson.random.shuffle(u32, lesson.order);
        const i = lesson.order[lesson.at];
        const x, const y = place(lesson.goal, i);
        const color = lesson.goal.colors[i];
        const right = [3]f32{ part(color.r), part(color.g), part(color.b) };
        lesson.sum += painter.learn(x, y, right, rate);
        lesson.at += 1;
        if (lesson.at < lesson.order.len) return null;
        defer {
            lesson.at = 0;
            lesson.sum = 0;
        }
        return lesson.sum / @as(f32, @floatFromInt(lesson.order.len));
    }

    fn part(n: u8) f32 {
        return @as(f32, @floatFromInt(n)) / 255;
    }
};
// #endregion lesson

// #region test
const coins = @import("coins.zig");
const resize = @import("resize.zig");

test "it gets better, and it's soon much better than one colour for everything" {
    const gpa = std.testing.allocator;
    const photo = try coins.photo(gpa, 1, 0);
    defer photo.deinit(gpa);
    const goal = try resize.average(gpa, photo, 32, 24);
    defer goal.deinit(gpa);
    var random: std.Random.DefaultPrng = .init(51);
    var painter: Painter = .init(random.random());
    var lesson: Lesson = try .init(gpa, goal, random.random());
    defer lesson.deinit(gpa);

    // The best that one colour can do: the average, and how far the pixels are from it.
    var average: [3]f32 = @splat(0);
    const count: f32 = @floatFromInt(goal.colors.len);
    for (goal.colors) |c| for (&average, [_]u8{ c.r, c.g, c.b }) |*a, n| {
        a.* += Lesson.part(n) / count;
    };
    var plain: f32 = 0;
    for (goal.colors) |c| for (average, [_]u8{ c.r, c.g, c.b }) |a, n| {
        plain += (Lesson.part(n) - a) * (Lesson.part(n) - a) / (3 * count);
    };

    var wrong: f32 = 0;
    var round: usize = 0;
    while (round < 60) if (lesson.step(&painter, 0.03)) |some| {
        wrong = some;
        round += 1;
    };
    try std.testing.expect(wrong < plain / 5);
}

test "the way it changes the weights is downhill: compared with trying it out" {
    var random: std.Random.DefaultPrng = .init(7);
    const painter: Painter = .init(random.random());
    const right = [3]f32{ 0.9, 0.2, 0.4 };
    const wrongAt = struct {
        fn of(some: Painter, goal: [3]f32) f32 {
            const answer, _ = some.forward(inputFor(0.3, -0.6));
            var sum: f32 = 0;
            for (answer, goal) |a, g| sum += (a - g) * (a - g) / 2;
            return sum;
        }
    }.of;
    var learned = painter;
    _ = learned.learn(0.3, -0.6, right, 1);
    // A weight of the first layer: move it a little by hand, and see how much the mistake changes.
    for ([_]usize{ 0, 5, 40 }) |i| {
        const before: [inputs]f32 = painter.first[i];
        const after: [inputs]f32 = learned.first[i];
        var more = before;
        var less = before;
        more[3] += 0.01;
        less[3] -= 0.01;
        var a = painter;
        a.first[i] = more;
        var b = painter;
        b.first[i] = less;
        const slope = (wrongAt(a, right) - wrongAt(b, right)) / 0.02;
        try std.testing.expectApproxEqAbs(slope, before[3] - after[3], 0.0005);
    }
}
// #endregion test
