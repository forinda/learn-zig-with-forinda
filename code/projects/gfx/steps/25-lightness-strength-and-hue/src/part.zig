//! Drawings made of parts that hang on other parts: a wheel on a bicycle, a hand on an arm.

const std = @import("std");
const angle = @import("angle.zig");
const matrix = @import("matrix.zig");
const place = @import("place.zig");
const Place = place.Place;
const Point = @import("geometry.zig").Point;

// #region part
/// One part. It only knows its place on its parent.
pub const Part = struct {
    /// Which part it hangs on: a place in the same list, before this one. `null` hangs on the world itself.
    parent: ?usize,
    on_parent: Place,
};

/// Works out where every part is in the world, from the top of the tree down.
pub fn inWorld(parts: []const Part, out: []Place) void {
    for (parts, out[0..parts.len], 0..) |part, *world, i| {
        const parent = part.parent orelse {
            world.* = part.on_parent;
            continue;
        };
        std.debug.assert(parent < i); // the parent has to be finished first
        world.* = out[parent].times(3, part.on_parent);
    }
}
// #endregion part

// #region test
fn expectPoint(expected: Point, actual: Point) !void {
    try std.testing.expectApproxEqAbs(expected.x, actual.x, 0.0001);
    try std.testing.expectApproxEqAbs(expected.y, actual.y, 0.0001);
}

/// An upper arm and a lower arm, both 2 long, and a hand at the end.
fn arm(shoulder: f32, elbow: f32) [3]Part {
    return .{
        .{ .parent = null, .on_parent = turned(shoulder) },
        .{ .parent = 0, .on_parent = place.chain(&.{ turned(elbow), place.move(2, 0) }) },
        .{ .parent = 1, .on_parent = place.move(2, 0) },
    };
}

fn turned(degrees: f32) Place {
    return place.from(matrix.rotation(angle.radians(degrees)));
}

test "the shoulder moves the whole arm, and the elbow only what hangs on it" {
    const nought: Point = .{ .x = 0, .y = 0 };
    var world: [3]Place = undefined;
    inWorld(&arm(0, 0), &world);
    try expectPoint(.{ .x = 2, .y = 0 }, place.put(world[1], nought));
    try expectPoint(.{ .x = 4, .y = 0 }, place.put(world[2], nought));

    inWorld(&arm(90, 0), &world);
    try expectPoint(.{ .x = 0, .y = 2 }, place.put(world[1], nought));
    try expectPoint(.{ .x = 0, .y = 4 }, place.put(world[2], nought));

    inWorld(&arm(90, -90), &world);
    try expectPoint(.{ .x = 0, .y = 2 }, place.put(world[1], nought));
    try expectPoint(.{ .x = 2, .y = 2 }, place.put(world[2], nought));
}

test "nothing bends: the hand stays 2 from the elbow" {
    const nought: Point = .{ .x = 0, .y = 0 };
    for (0..36) |i| {
        var world: [3]Place = undefined;
        inWorld(&arm(@floatFromInt(i * 10), @floatFromInt(i * 25)), &world);
        const elbow = place.put(world[1], nought);
        const hand = place.put(world[2], nought);
        try std.testing.expectApproxEqAbs(2, std.math.hypot(hand.x - elbow.x, hand.y - elbow.y), 0.0001);
    }
}
// #endregion test
