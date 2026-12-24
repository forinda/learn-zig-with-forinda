//! Learning: a line finds its own weight and bias from examples, by walking downhill.

const std = @import("std");

pub const Example = struct { x: f32, y: f32 };

// #region line
/// A neuron with one input: y = w × x + b.
pub const Line = struct {
    w: f32 = 0,
    b: f32 = 0,

    pub fn answer(line: Line, x: f32) f32 {
        return line.w * x + line.b;
    }
};

/// How wrong a line is: each mistake squared, averaged over the examples. 0 is perfect.
pub fn loss(line: Line, examples: []const Example) f32 {
    var total: f32 = 0;
    for (examples) |e| {
        const mistake = line.answer(e.x) - e.y;
        total += mistake * mistake;
    }
    return total / @as(f32, @floatFromInt(examples.len));
}
// #endregion line

// #region slopes
/// The slope of the loss for w and for b: how fast the loss grows when each one grows.
pub fn slopes(line: Line, examples: []const Example) Line {
    var s: Line = .{};
    for (examples) |e| {
        const mistake = line.answer(e.x) - e.y;
        s.w += 2 * mistake * e.x;
        s.b += 2 * mistake;
    }
    const n: f32 = @floatFromInt(examples.len);
    return .{ .w = s.w / n, .b = s.b / n };
}
// #endregion slopes

// #region nudge
/// The same slopes, measured: move each number a little both ways and see what the loss does. Slow, but hard to get
/// wrong, so it checks `slopes`.
pub fn measuredSlopes(line: Line, examples: []const Example) Line {
    const h = 0.01;
    var up = line;
    var down = line;
    up.w += h;
    down.w -= h;
    const w = (loss(up, examples) - loss(down, examples)) / (2 * h);
    up = line;
    down = line;
    up.b += h;
    down.b -= h;
    return .{ .w = w, .b = (loss(up, examples) - loss(down, examples)) / (2 * h) };
}
// #endregion nudge

// #region step
/// One step of gradient descent: each number moves against its slope, `rate` times as far as the slope is steep.
pub fn step(line: *Line, examples: []const Example, rate: f32) void {
    const s = slopes(line.*, examples);
    line.w -= rate * s.w;
    line.b -= rate * s.b;
}
// #endregion step

// #region test
/// Minutes to ride x kilometres: two for each, and one to get going.
pub const rides = [_]Example{ .{ .x = 0, .y = 1 }, .{ .x = 1, .y = 3 }, .{ .x = 2, .y = 5 }, .{ .x = 3, .y = 7 } };

test "the slopes match the measured ones" {
    for ([_]Line{ .{}, .{ .w = 1, .b = -2 }, .{ .w = 3, .b = 4 } }) |line| {
        const formula = slopes(line, &rides);
        const measured = measuredSlopes(line, &rides);
        try std.testing.expectApproxEqAbs(measured.w, formula.w, 0.01);
        try std.testing.expectApproxEqAbs(measured.b, formula.b, 0.01);
    }
}

test "a line learns two minutes a kilometre and one to get going" {
    var line: Line = .{};
    for (0..500) |_| step(&line, &rides, 0.05);
    try std.testing.expectApproxEqAbs(2, line.w, 0.01);
    try std.testing.expectApproxEqAbs(1, line.b, 0.01);
}
// #endregion test
