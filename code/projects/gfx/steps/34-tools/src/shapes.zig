//! Boxes, circles and a bucket of paint, for sprites.

const std = @import("std");
const Line = @import("line.zig").Line;
const Pixel = @import("picture.zig").Pixel;
const Sprite = @import("sprite.zig").Sprite;

// #region shape
pub const Kind = enum { line, box, circle };

/// A line and a box go from one corner to the other. A circle has its middle at `from`, and goes through `to`.
pub fn draw(sprite: Sprite, kind: Kind, from: Pixel, to: Pixel, mark: u8) void {
    switch (kind) {
        .line => {
            var line: Line = .between(from, to);
            while (line.next()) |p| put(sprite, p, mark);
        },
        .box => {
            const corners = [_]Pixel{ from, .{ .x = to.x, .y = from.y }, to, .{ .x = from.x, .y = to.y } };
            for (corners, 0..) |corner, i| draw(sprite, .line, corner, corners[(i + 1) % 4], mark);
        },
        .circle => circle(sprite, from, @max(@abs(to.x - from.x), @abs(to.y - from.y)), mark),
    }
}

/// Outside of the sprite, nothing happens.
fn put(sprite: Sprite, p: Pixel, mark: u8) void {
    if (sprite.at(p)) |spot| spot.* = mark;
}
// #endregion shape

// #region circle
fn circle(sprite: Sprite, middle: Pixel, radius: u32, mark: u8) void {
    // Start at the right, and go up an eighth of the way round. The other seven eighths are its mirror pictures.
    var x: i32 = @intCast(radius);
    var y: i32 = 0;
    var over: i32 = 0; // x * x + y * y - radius * radius: how far it's outside
    while (x >= y) {
        for ([_]Pixel{ .{ .x = x, .y = y }, .{ .x = y, .y = x } }) |p| {
            for ([_]i32{ 1, -1 }) |h| for ([_]i32{ 1, -1 }) |v| {
                put(sprite, .{ .x = middle.x + h * p.x, .y = middle.y + v * p.y }, mark);
            };
        }
        over += 2 * y + 1;
        y += 1;
        // More than half a pixel outside: one to the left.
        if (over >= x) {
            over -= 2 * x - 1;
            x -= 1;
        }
    }
}
// #endregion circle

// #region bucket
/// Pours paint: `start`, its neighbours of the same colour, their neighbours, and so on. `waiting` needs room for as many
/// pixels as the sprite has.
pub fn pour(sprite: Sprite, start: Pixel, mark: u8, waiting: []Pixel) void {
    const old = (sprite.at(start) orelse return).*;
    if (old == mark) return; // or it would never end

    put(sprite, start, mark);
    waiting[0] = start;
    var count: usize = 1;
    while (count > 0) {
        count -= 1;
        const p = waiting[count];
        for ([_]Pixel{
            .{ .x = p.x + 1, .y = p.y }, .{ .x = p.x - 1, .y = p.y },
            .{ .x = p.x, .y = p.y + 1 }, .{ .x = p.x, .y = p.y - 1 },
        }) |next| {
            const spot = sprite.at(next) orelse continue;
            if (spot.* != old) continue;
            // Painted before it waits, so that no pixel ever waits twice.
            spot.* = mark;
            waiting[count] = next;
            count += 1;
        }
    }
}
// #endregion bucket

// #region test
fn expectShape(width: u31, height: u31, kind: Kind, from: Pixel, to: Pixel, expected: []const u8) !void {
    const gpa = std.testing.allocator;
    const sprite: Sprite = try .init(gpa, width, height);
    defer sprite.deinit(gpa);
    draw(sprite, kind, from, to, '#');
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    try sprite.write(&out.writer);
    try std.testing.expectEqualStrings(expected, out.written());
}

test "a box, from any corner to the other" {
    const expected = ".....\n.###.\n.#.#.\n.###.\n";
    try expectShape(5, 4, .box, .{ .x = 1, .y = 1 }, .{ .x = 3, .y = 3 }, expected);
    try expectShape(5, 4, .box, .{ .x = 3, .y = 1 }, .{ .x = 1, .y = 3 }, expected);
}

test "a circle of radius 3" {
    try expectShape(7, 7, .circle, .{ .x = 3, .y = 3 }, .{ .x = 6, .y = 3 },
        \\..###..
        \\.#...#.
        \\#.....#
        \\#.....#
        \\#.....#
        \\.#...#.
        \\..###..
        \\
    );
}

test "no pixel of a circle is more than half a pixel off" {
    const gpa = std.testing.allocator;
    for (0..30) |radius| {
        const sprite: Sprite = try .init(gpa, 61, 61);
        defer sprite.deinit(gpa);
        circle(sprite, .{ .x = 30, .y = 30 }, @intCast(radius), '#');
        for (sprite.marks, 0..) |mark, i| if (mark == '#') {
            const x = @abs(@as(f32, @floatFromInt(i % 61)) - 30);
            const y = @abs(@as(f32, @floatFromInt(i / 61)) - 30);
            // Along the shorter way, left and right or up and down.
            const true_long = @sqrt(@as(f32, @floatFromInt(radius * radius)) - @min(x, y) * @min(x, y));
            try std.testing.expect(@abs(@max(x, y) - true_long) <= 0.5);
        };
    }
}

test "the bucket stops at a line, also at a slanted one" {
    const gpa = std.testing.allocator;
    const sprite: Sprite = try .init(gpa, 8, 6);
    defer sprite.deinit(gpa);
    draw(sprite, .line, .{ .x = 0, .y = 4 }, .{ .x = 7, .y = 1 }, '#');
    const waiting = try gpa.alloc(Pixel, sprite.marks.len);
    defer gpa.free(waiting);
    pour(sprite, .{ .x = 7, .y = 5 }, 'o', waiting);
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    try sprite.write(&out.writer);
    try std.testing.expectEqualStrings(
        \\........
        \\......##
        \\....##oo
        \\..##oooo
        \\##oooooo
        \\oooooooo
        \\
    , out.written());
}

test "pouring the same colour again changes nothing, and it ends" {
    const gpa = std.testing.allocator;
    const sprite: Sprite = try .init(gpa, 16, 16);
    defer sprite.deinit(gpa);
    const waiting = try gpa.alloc(Pixel, sprite.marks.len);
    defer gpa.free(waiting);
    pour(sprite, .{ .x = 3, .y = 3 }, 'o', waiting);
    for (sprite.marks) |mark| try std.testing.expectEqual('o', mark);
    pour(sprite, .{ .x = 3, .y = 3 }, 'o', waiting);
}
// #endregion test
