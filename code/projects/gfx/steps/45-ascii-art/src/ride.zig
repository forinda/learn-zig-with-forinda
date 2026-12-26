//! A small game: a rider, a road, and stones to jump over. All lengths are in pixels.

const std = @import("std");
const Art = @import("art.zig").Art;
const Color = @import("color.zig").Color;
const film_ = @import("film.zig");
const picture_ = @import("picture.zig");
const Picture = picture_.Picture;
const Pixel = picture_.Pixel;
const Sprite = @import("sprite.zig").Sprite;
const sprite_ = @import("sprite.zig");

// #region touch
/// Whether two sprites share a pixel that's painted in both.
pub fn touch(a: Sprite, at_a: Pixel, b: Sprite, at_b: Pixel) bool {
    for (a.marks, 0..) |mark, i| {
        if (mark == sprite_.clear) continue;
        const x: i32 = @intCast(i % a.width);
        const y: i32 = @intCast(i / a.width);
        const other = b.at(.{ .x = at_a.x + x - at_b.x, .y = at_a.y + y - at_b.y }) orelse continue;
        if (other.* != sprite_.clear) return true;
    }
    return false;
}
// #endregion touch

// #region ride
pub const Ride = struct {
    /// How far it has gone, how high it is, and how fast it goes up.
    way: f32 = 0,
    up: f32 = 0,
    rise: f32 = 0,
    crashed: bool = false,

    /// The game goes on in small steps, equally many on every computer.
    pub const steps_per_second = 60;
    const step = 1.0 / @as(f32, steps_per_second);
    const pull = 178;
    const jump_speed = 80;

    pub fn jump(ride: *Ride) void {
        if (ride.up == 0) ride.rise = jump_speed;
    }

    fn speed(ride: Ride) f32 {
        return @min(45 + ride.way / 100, 90);
    }

    /// One step on. Nothing moves after a crash.
    pub fn update(ride: *Ride, art: Art) void {
        if (ride.crashed) return;
        ride.way += ride.speed() * step;
        ride.up += ride.rise * step;
        ride.rise -= pull * step;
        if (ride.up <= 0) {
            ride.up = 0;
            ride.rise = 0;
        }
        const rider = ride.frame(art);
        var stones = ride.stonesAhead();
        while (stones.next()) |x| {
            if (touch(rider, ride.place(rider), stone, .{ .x = x, .y = ground - stone.height })) ride.crashed = true;
        }
    }

    /// The pedals turn with the way and not with the clock: six pixels for each frame.
    fn frame(ride: Ride, art: Art) Sprite {
        return art.film.frame(film_.frameAt(art.loop, art.film.count(), 6, @intFromFloat(ride.way)));
    }

    fn place(ride: Ride, rider: Sprite) Pixel {
        return .{ .x = 10, .y = ground - rider.height - @as(i32, @intFromFloat(@round(ride.up))) };
    }

    /// Jumps so that it's highest above the middle of a stone.
    pub fn jumpByItself(ride: *Ride, art: Art) void {
        const middle = 10 + @as(f32, @floatFromInt(art.film.sheet.width)) / 2;
        var stones = ride.stonesAhead();
        while (stones.next()) |x| {
            const far = @as(f32, @floatFromInt(x)) + 4 - middle;
            if (far > 0 and far <= ride.speed() * jump_speed / pull) ride.jump();
        }
    }
    // #endregion ride

    // #region stones
    /// The stones that you can see, as columns on the screen.
    const Stones = struct {
        way: i32,
        i: u32,

        fn next(stones: *Stones) ?i32 {
            while (true) : (stones.i += 1) {
                const x = stoneAt(stones.i) - stones.way;
                if (x >= width) return null;
                if (x + stone.width <= 0) continue;
                stones.i += 1;
                return x;
            }
        }
    };

    fn stonesAhead(ride: Ride) Stones {
        const way: i32 = @intFromFloat(ride.way);
        return .{ .way = way, .i = @intCast(@divFloor(@max(way - 200, 0), gap)) };
    }

    /// Where stone `i` lies. It looks like chance, but it's the same each time.
    fn stoneAt(i: u32) i32 {
        var random: std.Random.DefaultPrng = .init(i);
        return 100 + @as(i32, @intCast(i)) * gap + random.random().uintLessThan(u8, 35);
    }

    const gap = 95;
    // #endregion stones

    // #region draw
    pub const width = 80;
    pub const height = 44;
    const ground = 38;

    pub fn draw(ride: Ride, art: Art, picture: Picture) void {
        for (picture.colors, 0..) |*color, i| {
            const x: f32 = @floatFromInt(i % width);
            const y: f32 = @floatFromInt(i / width);
            // The hills are far away, so they go by more slowly.
            const hill = 22 - 5 * @sin((x + ride.way / 4) / 11) - 2 * @sin((x + ride.way / 4) / 4.3);
            color.* = if (y >= ground) road else if (y >= hill) meadow else sky;
        }
        // Marks on the road, 16 apart.
        for (0..width) |x| {
            const along = x + @as(usize, @intFromFloat(ride.way));
            if (along % 16 < 6) picture.set(.{ .x = @intCast(x), .y = ground + 3 }, line);
        }
        var stones = ride.stonesAhead();
        while (stones.next()) |x| stone.stamp(stone_colors, picture, .{ .x = x, .y = ground - stone.height });
        const rider = ride.frame(art);
        rider.stamp(art.palette, picture, ride.place(rider));
    }
    // #endregion draw
};

const sky: Color = .{ .r = 150, .g = 195, .b = 240 };
const meadow: Color = .{ .r = 120, .g = 175, .b = 95 };
const road: Color = .{ .r = 90, .g = 95, .b = 105 };
const line: Color = .{ .r = 200, .g = 205, .b = 210 };

var stone_marks = "..aaaa..".* ++ ".aabbbb.".* ++ "aabbbbbb".* ++ "abbbbbbb".* ++ "bbbbbbbb".*;
const stone: Sprite = .{ .width = 8, .height = 5, .marks = &stone_marks };
const stone_colors: sprite_.Palette = .{
    .marks = "ab",
    .colors = &.{ .{ .r = 150, .g = 150, .b = 155 }, .{ .r = 62, .g = 60, .b = 70 } },
};

// #region test
fn testRider(arena: std.mem.Allocator) !Art {
    return .parse(arena, @embedFile("rider.art"));
}

test "sprites touch only where both are painted" {
    var a = "r..r".*;
    const corners: Sprite = .{ .width = 2, .height = 2, .marks = &a };
    // The boxes overlap, but the painted corners don't.
    try std.testing.expect(!touch(corners, .{ .x = 0, .y = 0 }, corners, .{ .x = 1, .y = 0 }));
    try std.testing.expect(touch(corners, .{ .x = 0, .y = 0 }, corners, .{ .x = 1, .y = 1 }));
    try std.testing.expect(!touch(corners, .{ .x = 0, .y = 0 }, corners, .{ .x = 9, .y = 0 }));
}

test "without a jump, the first stone ends it" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const art = try testRider(arena.allocator());
    var ride: Ride = .{};
    for (0..60 * 5) |_| ride.update(art);
    try std.testing.expect(ride.crashed);
    try std.testing.expect(ride.way > 60 and ride.way < 140);
}

test "with a jump at the right moment, it goes on for two minutes" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const art = try testRider(arena.allocator());
    var ride: Ride = .{};
    for (0..60 * 120) |_| {
        ride.jumpByItself(art);
        ride.update(art);
        try std.testing.expect(ride.up >= 0);
    }
    try std.testing.expect(!ride.crashed);
}

test "nobody jumps in the air" {
    var ride: Ride = .{ .up = 5, .rise = -10 };
    ride.jump();
    try std.testing.expectEqual(-10, ride.rise);
}
// #endregion test
