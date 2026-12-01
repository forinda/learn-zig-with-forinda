//! The field: the roster as text, and loading the riders from it.

const std = @import("std");

const Event = @import("race.zig").Event;
const Race = @import("race.zig").Race;
const Rider = @import("race.zig").Rider;
const aheadOf = @import("race.zig").aheadOf;
const riderName = @import("race.zig").riderName;
const ParseError = @import("course.zig").ParseError;
const compile_pass_text = @import("course.zig").compile_pass_text;
const number = @import("course.zig").number;
const parseCourse = @import("course.zig").parseCourse;

/// The field as text, one rider a line: speed on the flat, speed on a climb (m/s), and its name.
/// Rider A is the first line, B the second, and so on.
pub const roster_text =
    \\10.0 6.2 Alloc
    \\10.4 5.6 Buffer
    \\9.8 6.4 Comptime
    \\10.1 6.0 Defer
    \\9.6 6.8 Errdefer
    \\10.2 5.8 Flush
    \\9.9 6.3 Generic
    \\10.3 5.9 Heap
;

/// What can go wrong loading a roster: a bad number, a line with no name, or running out of memory.
const RosterError = ParseError || error{ MissingName, OutOfMemory };

/// Loads the riders in `text`. Allocates the field and each rider's name: free it all with `freeField`.
pub fn loadField(gpa: std.mem.Allocator, text: []const u8) RosterError![]Rider {
    var field: std.ArrayList(Rider) = .empty; // grows one rider at a time: no need to count first
    errdefer field.deinit(gpa); // only if we return an error: on success the caller owns the riders
    errdefer for (field.items) |rider| gpa.free(rider.full_name); // runs first: last in, first out

    var lines = std.mem.tokenizeScalar(u8, text, '\n');
    while (lines.next()) |line| {
        var words = std.mem.tokenizeScalar(u8, line, ' ');
        const speed_mps = try number(words.next());
        const climb_mps = try number(words.next());
        const full_name = std.mem.trim(u8, words.rest(), " \t\r");
        if (full_name.len == 0) return error.MissingName;
        const owned_name = try gpa.dupe(u8, full_name); // a copy: the field mustn't depend on `text`
        errdefer gpa.free(owned_name); // if the append below fails, this name isn't in the list yet
        try field.append(gpa, .{
            .name = riderName(field.items.len),
            .speed_mps = speed_mps,
            .climb_mps = climb_mps,
            .full_name = owned_name,
        });
    }
    return field.toOwnedSlice(gpa); // the list's memory, exactly as long as the field, now the caller's
}

/// Frees what `loadField` allocated: each name, then the field.
pub fn freeField(gpa: std.mem.Allocator, field: []Rider) void {
    for (field) |rider| gpa.free(rider.full_name);
    gpa.free(field);
}

test "the roster loads eight riders, each with a name of its own" {
    const field = try loadField(std.testing.allocator, roster_text);
    defer freeField(std.testing.allocator, field);
    try std.testing.expectEqual(@as(usize, 8), field.len);
    try std.testing.expectEqual(@as(u8, 'E'), field[4].name);
    try std.testing.expectEqualStrings("Errdefer", field[4].full_name);
    try std.testing.expectEqual(@as(f64, 6.8), field[4].climb_mps);
}

test "a bad line is an error, and what was made before it is freed" {
    // std.testing.allocator fails the test if anything allocated here isn't freed.
    try std.testing.expectError(error.BadNumber, loadField(std.testing.allocator, "10 6 Alloc\n10 x Buffer"));
    try std.testing.expectError(error.MissingName, loadField(std.testing.allocator, "10 6 Alloc\n10 6"));
}

fn loadAndFree(gpa: std.mem.Allocator, text: []const u8) !void {
    const field = try loadField(gpa, text);
    freeField(gpa, field);
}

test "whichever allocation fails, loadField leaks nothing" {
    try std.testing.checkAllAllocationFailures(std.testing.allocator, loadAndFree, .{roster_text});
}

test "a roster of twelve riders races" {
    const text = roster_text ++ "\n10.0 6.0 Iterator\n9.7 6.6 Join\n10.5 5.5 Keyword\n9.9 6.1 Lambda";
    const field = try loadField(std.testing.allocator, text);
    defer freeField(std.testing.allocator, field);
    try std.testing.expectEqual(@as(usize, 12), field.len);
    var race = try Race.fromField(.{ .name = "Flat Kilometre", .distance_m = 1000 }, field);
    var events: [16]Event = undefined;
    while (!race.done()) _ = race.step(&events);
    try std.testing.expectEqual(@as(?u8, 'K'), race.winner); // Keyword is the fastest on the flat
}

test "the race order is right after every step of a whole race" {
    const gpa = std.testing.allocator;
    const course = try parseCourse(gpa, "Compile Pass", compile_pass_text);
    defer gpa.free(course.segments);
    const field = try loadField(gpa, roster_text);
    defer freeField(gpa, field);
    var race = try Race.fromField(course, field);
    try race.trackOrder(gpa);
    defer gpa.free(race.order);
    var expected: [8]usize = undefined;
    var events: [16]Event = undefined;
    while (!race.done()) {
        _ = race.step(&events);
        for (&expected, 0..) |*e, i| e.* = i;
        std.mem.sort(usize, &expected, race.riders, aheadOf); // a fresh, full sort to compare with
        try std.testing.expectEqualSlices(usize, &expected, race.order);
    }
}

test "everyone who led at some point is in the set, once" {
    const gpa = std.testing.allocator;
    const course = try parseCourse(gpa, "Compile Pass", compile_pass_text);
    defer gpa.free(course.segments);
    const field = try loadField(gpa, roster_text);
    defer freeField(gpa, field);
    var race = try Race.fromField(course, field);
    try race.trackLeaders(gpa);
    defer race.led.deinit(gpa);
    var events: [16]Event = undefined;
    while (!race.done()) _ = race.step(&events);
    try std.testing.expectEqual(@as(usize, 3), race.led.count()); // Buffer, Errdefer, Heap
    try std.testing.expect(race.led.isSet(1));
    try std.testing.expect(race.led.isSet(4));
    try std.testing.expect(race.led.isSet(7));
}
