//! The road drawn as a line of text, with each rider's letter where it is.

const std = @import("std");

const Rider = @import("race.zig").Rider;
const leaderOf = @import("race.zig").leaderOf;
const ridersAt = @import("race.zig").ridersAt;
const Screen = @import("screen.zig").Screen;

/// Draws the road into `buf`: dashes, with each rider's letter where it is along the course. Returns the line.
pub fn drawRoad(buf: []u8, field: []const Rider, distance_m: f64, you: usize) []const u8 {
    @memset(buf, '-');
    const last: f64 = @floatFromInt(buf.len - 1);
    // Riders close together share a column, and the last letter written there is the one you see:
    // the rest of the field first, then you (the rider at index `you`), then the leader, so you always
    // see the race's leader, and yourself unless you're in the leader's column.
    const first = leaderOf(field);
    for (field, 0..) |rider, i| {
        if (i != first and i != you) buf[columnOf(rider.position_m, distance_m, last)] = rider.name;
    }
    if (first != you) buf[columnOf(field[you].position_m, distance_m, last)] = field[you].name;
    buf[columnOf(field[first].position_m, distance_m, last)] = field[first].name;
    return buf;
}

// #region frame
/// The race as a three-row frame: the road (drawn straight into row 0), a ruler with a mark every km, and an
/// arrow under you. `screen` is a pointer: the frame is drawn into the caller's screen, not a copy of it.
pub fn drawFrame(screen: *Screen, field: []const Rider, distance_m: f64, you: usize) void {
    screen.clear();
    _ = drawRoad(screen.row(0), field, distance_m, you); // a row is a slice of the screen: no copying
    const last: f64 = @floatFromInt(screen.width - 1);
    const ruler = screen.row(1);
    @memset(ruler, '.');
    var km_m: f64 = 0;
    while (km_m <= distance_m) : (km_m += 1000) ruler[columnOf(km_m, distance_m, last)] = '|';
    const column = columnOf(field[you].position_m, distance_m, last);
    screen.at(column, 2).* = '^'; // one cell, through a pointer to it
    screen.write(column + 2, 2, "you");
}
// #endregion frame

/// The column (0 to `last`) for a rider at `position_m` of `distance_m`.
fn columnOf(position_m: f64, distance_m: f64, last: f64) usize {
    const along = @min(position_m / distance_m, 1.0); // 0 at the start, 1 at the line
    return @intFromFloat(along * last);
}

test "a rider at the start is at column 0" {
    var road: [8]u8 = undefined;
    var buf: [8]Rider = undefined;
    const line = drawRoad(&road, ridersAt(&buf, &.{0}), 100, 0);
    try std.testing.expectEqual(@as(u8, 'A'), line[0]);
}

test "a rider at the line is at the last column" {
    var road: [8]u8 = undefined;
    var buf: [8]Rider = undefined;
    const line = drawRoad(&road, ridersAt(&buf, &.{100}), 100, 0);
    try std.testing.expectEqual(@as(u8, 'A'), line[7]);
}

test "two riders, two letters" {
    var road: [8]u8 = undefined;
    var buf: [8]Rider = undefined;
    const line = drawRoad(&road, ridersAt(&buf, &.{ 0, 50 }), 100, 0);
    try std.testing.expectEqual(@as(u8, 'A'), line[0]);
    try std.testing.expectEqual(@as(u8, 'B'), line[3]); // halfway along 8 columns (0..7): 3.5, rounded down
    try std.testing.expectEqual(@as(u8, '-'), line[1]);
}

test "when riders share a column, the leader's letter shows" {
    var road: [8]u8 = undefined;
    var buf: [8]Rider = undefined;
    const line = drawRoad(&road, ridersAt(&buf, &.{ 10.5, 10 }), 100, 0); // both in column 0; A is ahead
    try std.testing.expectEqual(@as(u8, 'A'), line[0]);
}

test "the player (rider A) shows when the leader is elsewhere" {
    var road: [8]u8 = undefined;
    var buf: [8]Rider = undefined;
    const line = drawRoad(&road, ridersAt(&buf, &.{ 10, 10.5, 90 }), 100, 0); // A and B share column 0; C leads
    try std.testing.expectEqual(@as(u8, 'A'), line[0]);
}

test "the road shows you, whichever rider you are" {
    var road: [8]u8 = undefined;
    var buf: [8]Rider = undefined;
    const line = drawRoad(&road, ridersAt(&buf, &.{ 10.5, 10, 90 }), 100, 1); // A and B share column 0; you are B
    try std.testing.expectEqual(@as(u8, 'B'), line[0]);
}
