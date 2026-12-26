//! Pictures one after another, so that they move.

const std = @import("std");
const sprite_ = @import("sprite.zig");
const Sprite = sprite_.Sprite;

// #region when
pub const Loop = enum {
    /// 1 2 3 1 2 3
    round,
    /// 1 2 3 2 1 2 3
    back_and_forth,
};

/// Which of `count` frames you see after `now` milliseconds, if each stays for `each`.
pub fn frameAt(loop: Loop, count: usize, each: u64, now: u64) usize {
    if (count < 2) return 0;
    const shown: usize = @intCast(now / each);
    switch (loop) {
        .round => return shown % count,
        .back_and_forth => {
            // There and back, without the first and the last one twice.
            const all = 2 * (count - 1);
            const i = shown % all;
            return @min(i, all - i);
        },
    }
}
// #endregion when

// #region film
/// Frames of the same size. They lie on one tall sheet, one below the other.
pub const Film = struct {
    sheet: Sprite,
    height: u31,

    /// `frames` empty ones.
    pub fn init(gpa: std.mem.Allocator, width: u31, height: u31, frames: u31) !Film {
        return .{ .sheet = try .init(gpa, width, height * frames), .height = height };
    }

    pub fn deinit(film: Film, gpa: std.mem.Allocator) void {
        film.sheet.deinit(gpa);
    }

    pub fn room(film: Film) usize {
        return film.sheet.height / film.height;
    }

    /// A window onto the sheet: whoever paints in this sprite paints on the sheet.
    pub fn frame(film: Film, i: usize) Sprite {
        const size = @as(usize, film.sheet.width) * film.height;
        return .{ .width = film.sheet.width, .height = film.height, .marks = film.sheet.marks[i * size ..][0..size] };
    }

    /// The film goes on up to the last frame that has something in it. An empty film still has one.
    pub fn count(film: Film) usize {
        const last = std.mem.lastIndexOfNone(u8, film.sheet.marks, &.{sprite_.clear}) orelse return 1;
        return last / film.frame(0).marks.len + 1;
    }
};
// #endregion film

// #region test
fn expectFrames(loop: Loop, count: usize, expected: []const usize) !void {
    for (expected, 0..) |frame, i| {
        // At the start of its time, and just before the end.
        try std.testing.expectEqual(frame, frameAt(loop, count, 150, i * 150));
        try std.testing.expectEqual(frame, frameAt(loop, count, 150, i * 150 + 149));
    }
}

test "round, and there and back" {
    try expectFrames(.round, 3, &.{ 0, 1, 2, 0, 1, 2, 0 });
    try expectFrames(.back_and_forth, 3, &.{ 0, 1, 2, 1, 0, 1, 2, 1 });
    // Two frames look the same both ways.
    try expectFrames(.back_and_forth, 2, &.{ 0, 1, 0, 1 });
    try expectFrames(.back_and_forth, 1, &.{ 0, 0, 0 });
}

test "a frame is a window onto the sheet" {
    const gpa = std.testing.allocator;
    const film: Film = try .init(gpa, 2, 2, 3);
    defer film.deinit(gpa);
    try std.testing.expectEqual(3, film.room());
    try std.testing.expectEqual(1, film.count());
    film.frame(1).at(.{ .x = 1, .y = 0 }).?.* = 'r';
    try std.testing.expectEqualStrings(".....r......", film.sheet.marks);
    try std.testing.expectEqual(2, film.count());
}
// #endregion test
