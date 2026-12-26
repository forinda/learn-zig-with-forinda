//! Shapes in a picture of yes and no: grow them, shrink them, and count them.

const std = @import("std");
const edges = @import("edges.zig");
const Picture = @import("picture.zig").Picture;

// #region mask
/// Yes or no for each pixel.
pub const Mask = struct {
    width: usize,
    on: []bool,

    fn height(mask: Mask) usize {
        return mask.on.len / mask.width;
    }

    /// Yes, where at least one of the nine pixels around it is on.
    pub fn grown(mask: Mask, gpa: std.mem.Allocator) !Mask {
        return mask.around(gpa, true);
    }

    /// Yes, where all nine are on. It's growing, seen from the side of the no.
    pub fn shrunk(mask: Mask, gpa: std.mem.Allocator) !Mask {
        return mask.around(gpa, false);
    }

    /// `wanted` if one of the nine is `wanted`, and otherwise the opposite. Past the edge, it's always off.
    fn around(mask: Mask, gpa: std.mem.Allocator, wanted: bool) !Mask {
        const on = try gpa.alloc(bool, mask.on.len);
        for (on, 0..) |*new, i| {
            const x = i % mask.width;
            const y = i / mask.width;
            const at_edge = x == 0 or y == 0 or x + 1 == mask.width or y + 1 == mask.height();
            new.* = !wanted;
            if (at_edge and !wanted) new.* = false;
            for (y -| 1..@min(y + 2, mask.height())) |q| for (x -| 1..@min(x + 2, mask.width)) |p| {
                if (mask.on[q * mask.width + p] == wanted) new.* = wanted;
            };
        }
        return .{ .width = mask.width, .on = on };
    }

    /// The opposite.
    pub fn turnedAround(mask: Mask, gpa: std.mem.Allocator) !Mask {
        const on = try gpa.alloc(bool, mask.on.len);
        for (on, mask.on) |*new, old| new.* = !old;
        return .{ .width = mask.width, .on = on };
    }
};
// #endregion mask

// #region blobs
/// Pixels that hang together.
pub const Blob = struct {
    size: usize = 0,
    /// The average of all their places.
    x: f32 = 0,
    y: f32 = 0,
    /// Whether it touches the edge of the picture.
    at_edge: bool = false,
};

/// One blob after another, from the top down. In `names`, each pixel gets the number of its blob, counted from 1, and 0
/// is none.
pub fn find(gpa: std.mem.Allocator, mask: Mask, names: []u32) ![]Blob {
    var blobs: std.ArrayList(Blob) = .empty;
    errdefer blobs.deinit(gpa);
    var waiting: std.ArrayList(usize) = .empty;
    defer waiting.deinit(gpa);
    @memset(names, 0);

    for (mask.on, 0..) |on, start| {
        if (!on or names[start] != 0) continue;
        // Nobody has been here, so it's a new one. Pour paint into it, and count along.
        var blob: Blob = .{};
        const name: u32 = @intCast(blobs.items.len + 1);
        names[start] = name;
        try waiting.append(gpa, start);
        while (waiting.pop()) |i| {
            const x = i % mask.width;
            const y = i / mask.width;
            blob.size += 1;
            blob.x += @floatFromInt(x);
            blob.y += @floatFromInt(y);
            if (x == 0 or y == 0 or x + 1 == mask.width or y + 1 == mask.height()) blob.at_edge = true;
            for ([_]?usize{
                if (x > 0) i - 1 else null,
                if (x + 1 < mask.width) i + 1 else null,
                if (y > 0) i - mask.width else null,
                if (y + 1 < mask.height()) i + mask.width else null,
            }) |near| {
                const j = near orelse continue;
                if (!mask.on[j] or names[j] != 0) continue;
                names[j] = name;
                try waiting.append(gpa, j);
            }
        }
        blob.x /= @floatFromInt(blob.size);
        blob.y /= @floatFromInt(blob.size);
        try blobs.append(gpa, blob);
    }
    return blobs.toOwnedSlice(gpa);
}
// #endregion blobs

// #region count
/// The things in a photo: everything that has an outline all around it. What touches the edge of the photo is taken for
/// the ground. Everything it returns is from `arena`.
pub fn things(arena: std.mem.Allocator, photo: Picture) ![]Blob {
    const outline: Mask = .{ .width = photo.width, .on = try edges.find(arena, photo, 2, 0.15, 0.4) };
    // Growing closes the gaps in it.
    const inside = try (try outline.grown(arena)).turnedAround(arena);
    // Shrinking and growing again takes away what's tiny.
    const clean = try (try inside.shrunk(arena)).grown(arena);

    const names = try arena.alloc(u32, clean.on.len);
    var some: std.ArrayList(Blob) = .empty;
    for (try find(arena, clean, names)) |blob| {
        if (!blob.at_edge) try some.append(arena, blob);
    }
    return some.items;
}
// #endregion count

// #region test
fn expectMask(expected: []const u8, mask: Mask) !void {
    var text: [64]u8 = undefined;
    for (mask.on, 0..) |on, i| text[i] = if (on) '#' else '.';
    try std.testing.expectEqualStrings(expected, text[0..mask.on.len]);
}

fn testMask(text: []const u8, on: []bool) Mask {
    for (text, on[0..text.len]) |c, *is| is.* = c == '#';
    return .{ .width = 7, .on = on[0..text.len] };
}

test "growing closes a gap, and shrinking brings back the size" {
    const gpa = std.testing.allocator;
    var on: [64]bool = undefined;
    const line = testMask("......." ++ "......." ++ ".##.##." ++ "......." ++ ".......", &on);
    const grown = try line.grown(gpa);
    defer gpa.free(grown.on);
    try expectMask("......." ++ "#######" ++ "#######" ++ "#######" ++ ".......", grown);
    const back = try grown.shrunk(gpa);
    defer gpa.free(back.on);
    try expectMask("......." ++ "......." ++ ".#####." ++ "......." ++ ".......", back);
}

test "shrinking and growing takes away a speck, and leaves the square" {
    const gpa = std.testing.allocator;
    var on: [64]bool = undefined;
    const old = "......." ++ ".###..." ++ ".###.#." ++ ".###..." ++ ".......";
    const less = try testMask(old, &on).shrunk(gpa);
    defer gpa.free(less.on);
    const again = try less.grown(gpa);
    defer gpa.free(again.on);
    try expectMask("......." ++ ".###..." ++ ".###..." ++ ".###..." ++ ".......", again);
}

test "blobs that only touch at a corner are two" {
    const gpa = std.testing.allocator;
    var on: [64]bool = undefined;
    var names: [21]u32 = undefined;
    const found = try find(gpa, testMask("......." ++ ".##..##" ++ "...#...", &on), &names);
    defer gpa.free(found);
    try std.testing.expectEqual(3, found.len);
    try std.testing.expectEqual(Blob{ .size = 2, .x = 1.5, .y = 1 }, found[0]);
    try std.testing.expect(found[1].at_edge);
    try std.testing.expectEqual(3, names[2 * 7 + 3]);
}

test "the end of a row and the start of the next aren't neighbours" {
    const gpa = std.testing.allocator;
    var on: [64]bool = undefined;
    var names: [14]u32 = undefined;
    const found = try find(gpa, testMask("......#" ++ "#......", &on), &names);
    defer gpa.free(found);
    try std.testing.expectEqual(2, found.len);
}

test "ten coins, with little noise and with more, small and large" {
    const coins = @import("coins.zig");
    for ([_]u31{ 1, 2, 3 }) |times| for ([_]f32{ 0, 0.12, 0.25 }) |noise| {
        var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer arena.deinit();
        const some = try things(arena.allocator(), try coins.photo(arena.allocator(), times, noise));
        try std.testing.expectEqual(coins.coins.len, some.len);
        // Each one is where a coin is.
        for (some) |thing| {
            const each: f32 = @floatFromInt(times);
            var close = false;
            for (coins.coins) |coin| {
                if (std.math.hypot(thing.x / each - coin.x, thing.y / each - coin.y) < 1.5) close = true;
            }
            try std.testing.expect(close);
        }
    };
}

test "an empty table has nothing on it" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const table: Picture = try .init(arena.allocator(), 40, 30, .{ .r = 70, .g = 88, .b = 82 });
    try std.testing.expectEqual(0, (try things(arena.allocator(), table)).len);
}
// #endregion test
