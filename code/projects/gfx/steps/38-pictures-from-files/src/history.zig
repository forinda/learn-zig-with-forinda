//! Every change to a sprite, in order, so that you can go back and forth.

const std = @import("std");
const Sprite = @import("sprite.zig").Sprite;

// #region history
/// One pixel that got another mark.
pub const Change = struct { pixel: u32, before: u8, after: u8 };

pub const History = struct {
    /// All changes, one after another.
    changes: std.ArrayList(Change) = .empty,
    /// Where each step ends in `changes`. One step can change many pixels.
    ends: std.ArrayList(usize) = .empty,
    /// How many steps are done. The ones after them are undone, and can be done again.
    done: usize = 0,

    pub fn deinit(history: *History, gpa: std.mem.Allocator) void {
        history.changes.deinit(gpa);
        history.ends.deinit(gpa);
    }

    /// A new step: whatever is different between the two. If nothing is, there's no step.
    pub fn record(history: *History, gpa: std.mem.Allocator, before: []const u8, after: []const u8) !void {
        if (std.mem.eql(u8, before, after)) return;
        // Whoever goes back and then paints has left the old way. What came after is gone.
        history.changes.shrinkRetainingCapacity(history.startOf(history.done));
        history.ends.shrinkRetainingCapacity(history.done);
        errdefer history.changes.shrinkRetainingCapacity(history.startOf(history.done));

        for (before, after, 0..) |b, a, i| {
            if (a != b) try history.changes.append(gpa, .{ .pixel = @intCast(i), .before = b, .after = a });
        }
        try history.ends.append(gpa, history.changes.items.len);
        history.done += 1;
    }

    pub fn undo(history: *History, sprite: Sprite) void {
        if (history.done == 0) return;
        history.done -= 1;
        for (history.step(history.done)) |change| sprite.marks[change.pixel] = change.before;
    }

    pub fn redo(history: *History, sprite: Sprite) void {
        if (history.done == history.ends.items.len) return;
        for (history.step(history.done)) |change| sprite.marks[change.pixel] = change.after;
        history.done += 1;
    }

    fn startOf(history: History, number: usize) usize {
        return if (number == 0) 0 else history.ends.items[number - 1];
    }

    fn step(history: History, number: usize) []const Change {
        return history.changes.items[history.startOf(number)..history.ends.items[number]];
    }
};
// #endregion history

// #region test
test "back to the start, and forth to the end" {
    const gpa = std.testing.allocator;
    var history: History = .{};
    defer history.deinit(gpa);
    const sprite: Sprite = try .init(gpa, 2, 2);
    defer sprite.deinit(gpa);

    for ([_][]const u8{ "r...", "rr..", "ww.b" }) |now| {
        try history.record(gpa, sprite.marks, now);
        @memcpy(sprite.marks, now);
    }
    for ([_][]const u8{ "rr..", "r...", "....", "...." }) |expected| {
        history.undo(sprite);
        try std.testing.expectEqualStrings(expected, sprite.marks);
    }
    for ([_][]const u8{ "r...", "rr..", "ww.b", "ww.b" }) |expected| {
        history.redo(sprite);
        try std.testing.expectEqualStrings(expected, sprite.marks);
    }
}

test "a step after going back cuts off what came next" {
    const gpa = std.testing.allocator;
    var history: History = .{};
    defer history.deinit(gpa);
    const sprite: Sprite = try .init(gpa, 2, 1);
    defer sprite.deinit(gpa);

    try history.record(gpa, "..", "r.");
    try history.record(gpa, "r.", "rr");
    @memcpy(sprite.marks, "rr");
    history.undo(sprite);
    try history.record(gpa, "r.", "rb");
    @memcpy(sprite.marks, "rb");
    history.redo(sprite);
    try std.testing.expectEqualStrings("rb", sprite.marks);
    try std.testing.expectEqual(2, history.ends.items.len);
    history.undo(sprite);
    history.undo(sprite);
    try std.testing.expectEqualStrings("..", sprite.marks);
}

test "nothing changed is no step" {
    const gpa = std.testing.allocator;
    var history: History = .{};
    defer history.deinit(gpa);
    try history.record(gpa, "r.", "r.");
    try std.testing.expectEqual(0, history.ends.items.len);
}
// #endregion test
