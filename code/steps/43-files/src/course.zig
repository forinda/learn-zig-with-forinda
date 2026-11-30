//! Courses: terrain, segments, reading a course from text, and how much it climbs.

const std = @import("std");

// The first race. Constants: they never change while the program runs.
pub const course_name = "Compile Pass";

pub const distance_km: f64 = 12.5;

/// The kinds of road: one name for each, instead of remembering what a gradient means.
pub const Terrain = enum {
    flat,
    climb,
    descent,

    /// The terrain of a road this steep (percent: up is positive, down is negative).
    pub fn of(gradient_pct: f64) Terrain {
        if (gradient_pct > 3) return .climb;
        if (gradient_pct < -3) return .descent;
        return .flat;
    }
};

/// How fast a 10 m/s rider goes on this terrain. A switch must cover every kind of terrain.
pub fn speedFor(terrain: Terrain) f64 {
    return switch (terrain) {
        .flat => 10.0,
        .climb => 6.0,
        .descent => 14.0,
    };
}

/// A stretch of road: where it starts and how steep it is, until the next one starts.
const Segment = struct {
    start_m: f64,
    gradient_pct: f64,
};

/// A course: its name, how long it is, and its road, segment by segment.
pub const Course = struct {
    name: []const u8,
    distance_m: f64,
    segments: []const Segment = &.{}, // no segments: flat all the way

    /// Which kinds of terrain this course has: a set with one bit per kind of `Terrain`.
    pub fn terrainKinds(self: Course) std.EnumSet(Terrain) {
        var kinds: std.EnumSet(Terrain) = .empty;
        for (self.segments) |segment| kinds.insert(Terrain.of(segment.gradient_pct));
        return kinds;
    }

    /// The terrain at `position_m`: that of the segment it's on (flat before the first).
    pub fn terrainAt(self: Course, position_m: f64) Terrain {
        const i = self.segmentAt(position_m) orelse return .flat;
        return Terrain.of(self.segments[i].gradient_pct);
    }

    /// Which segment `position_m` is on: the last one that starts at or before it, or `null` before the
    /// first. The segments are in order of where they start, so a binary search finds it: `partitionPoint`
    /// returns how many segments start at or before `position_m`.
    pub fn segmentAt(self: Course, position_m: f64) ?usize {
        const starts_before = std.sort.partitionPoint(Segment, self.segments, position_m, startsAtOrBefore);
        return if (starts_before == 0) null else starts_before - 1;
    }

    pub fn startsAtOrBefore(position_m: f64, segment: Segment) bool {
        return segment.start_m <= position_m;
    }
};

pub const compile_pass: Course = .{
    .name = course_name,
    .distance_m = distance_km * 1000,
    .segments = &.{
        .{ .start_m = 0, .gradient_pct = 0 },
        .{ .start_m = 4000, .gradient_pct = 6 }, // the climb
        .{ .start_m = 6000, .gradient_pct = -6 }, // the descent
        .{ .start_m = 8000, .gradient_pct = 0 },
    },
};

/// Compile Pass as text, one segment a line: the terrain, its length in metres, and (for climbs and
/// descents) its gradient in percent. A multiline string: each line starts with `\\`.
pub const compile_pass_text =
    \\flat 4000
    \\climb 2000 6
    \\descent 2000 -6
    \\flat 4500
;

/// Everything that can be wrong with a course's text: an error set.
pub const ParseError = error{ UnknownTerrain, MissingNumber, BadNumber, OutOfMemory };

/// Reads a course from `text` into `buf`. Returns the course, or an error saying what was wrong with the text.
pub fn parseCourse(gpa: std.mem.Allocator, name: []const u8, text: []const u8) ParseError!Course {
    var segments: std.ArrayList(Segment) = .empty; // starts with no memory, grows as segments are added
    errdefer segments.deinit(gpa);
    var start_m: f64 = 0;
    var lines = std.mem.tokenizeScalar(u8, text, '\n');
    while (lines.next()) |line| {
        var words = std.mem.tokenizeScalar(u8, line, ' ');
        const kind = words.next() orelse continue; // an empty line: skip it
        const length_m = try number(words.next());
        const gradient_pct: f64 = if (std.mem.eql(u8, kind, "flat"))
            0
        else if (std.mem.eql(u8, kind, "climb") or std.mem.eql(u8, kind, "descent"))
            try number(words.next())
        else
            return error.UnknownTerrain;
        try segments.append(gpa, .{ .start_m = start_m, .gradient_pct = gradient_pct });
        start_m += length_m;
    }
    // The list's memory becomes the course's: the caller frees `course.segments`.
    return .{ .name = name, .distance_m = start_m, .segments = try segments.toOwnedSlice(gpa) };
}

/// A second course, flatter: the riders who are fastest on the flat should do better here.
// #region plan
/// A course to race: its name and its road as text.
pub const CoursePlan = struct { name: []const u8, text: []const u8 };
// #endregion plan

pub const linker_loop_text =
    \\flat 5000
    \\climb 1000 4
    \\flat 6000
;

/// How much a course climbs, as prefix sums: the metres climbed from the start to where each segment
/// starts. The climbing between any two points is then a subtraction, however long the course.
pub const ClimbProfile = struct {
    course: Course,
    climbed_m: []f64,

    pub fn init(gpa: std.mem.Allocator, course: Course) !ClimbProfile {
        const climbed_m = try gpa.alloc(f64, course.segments.len);
        var total_m: f64 = 0;
        for (course.segments, climbed_m, 0..) |segment, *sum_m, i| {
            sum_m.* = total_m; // climbed before this segment starts
            const end_m = if (i + 1 < course.segments.len) course.segments[i + 1].start_m else course.distance_m;
            total_m += (end_m - segment.start_m) * @max(segment.gradient_pct, 0) / 100;
        }
        return .{ .course = course, .climbed_m = climbed_m };
    }

    pub fn deinit(self: ClimbProfile, gpa: std.mem.Allocator) void {
        gpa.free(self.climbed_m);
    }

    /// Metres climbed from the start to `position_m`: the sum up to its segment, plus the part of it ridden.
    pub fn to(self: ClimbProfile, position_m: f64) f64 {
        const at_m = @min(position_m, self.course.distance_m);
        const i = self.course.segmentAt(at_m) orelse return 0;
        const segment = self.course.segments[i];
        return self.climbed_m[i] + (at_m - segment.start_m) * @max(segment.gradient_pct, 0) / 100;
    }

    /// Metres climbed between two points.
    pub fn between(self: ClimbProfile, from_m: f64, to_m: f64) f64 {
        return self.to(to_m) - self.to(from_m);
    }
};

/// A word as a number: `MissingNumber` when there's no word, `BadNumber` when it isn't one.
pub fn number(word: ?[]const u8) ParseError!f64 {
    const w = word orelse return error.MissingNumber;
    return std.fmt.parseFloat(f64, w) catch error.BadNumber; // the library's own error becomes ours
}

test "climbs are slow, descents fast" {
    try std.testing.expectEqual(@as(f64, 6), speedFor(Terrain.of(5)));
    try std.testing.expectEqual(@as(f64, 14), speedFor(Terrain.of(-5)));
    try std.testing.expectEqual(@as(f64, 10), speedFor(Terrain.of(0)));
    try std.testing.expectEqual(@as(f64, 10), speedFor(Terrain.of(3)));
}

test "gradients map to terrain" {
    try std.testing.expectEqual(Terrain.descent, Terrain.of(-5));
    try std.testing.expectEqual(Terrain.flat, Terrain.of(0));
    try std.testing.expectEqual(Terrain.flat, Terrain.of(3));
    try std.testing.expectEqual(Terrain.climb, Terrain.of(5));
}

test "the course knows its terrain" {
    try std.testing.expectEqual(Terrain.flat, compile_pass.terrainAt(1000));
    try std.testing.expectEqual(Terrain.climb, compile_pass.terrainAt(5000));
    try std.testing.expectEqual(Terrain.descent, compile_pass.terrainAt(7000));
    try std.testing.expectEqual(Terrain.flat, compile_pass.terrainAt(9000));
}

test "Compile Pass parses into four segments" {
    const course = try parseCourse(std.testing.allocator, "Compile Pass", compile_pass_text);
    defer std.testing.allocator.free(course.segments);
    try std.testing.expectEqual(@as(usize, 4), course.segments.len);
    try std.testing.expectEqual(@as(f64, 12_500), course.distance_m);
    try std.testing.expectEqual(@as(f64, 4000), course.segments[1].start_m);
    try std.testing.expectEqual(@as(f64, 6), course.segments[1].gradient_pct);
    try std.testing.expectEqual(Terrain.descent, course.terrainAt(7000));
}

test "an unknown terrain is an error" {
    try std.testing.expectError(error.UnknownTerrain, parseCourse(std.testing.allocator, "x", "gravel 100"));
}

test "a missing number is an error" {
    try std.testing.expectError(error.MissingNumber, parseCourse(std.testing.allocator, "x", "flat"));
    try std.testing.expectError(error.MissingNumber, parseCourse(std.testing.allocator, "x", "climb 2000"));
}

test "a number that isn't one is an error" {
    try std.testing.expectError(error.BadNumber, parseCourse(std.testing.allocator, "x", "flat far"));
}

test "a course can have any number of segments" {
    var text: [20 * 9]u8 = undefined; // "flat 100\n" twenty times
    for (0..20) |i| @memcpy(text[i * 9 ..][0..9], "flat 100\n");
    const course = try parseCourse(std.testing.allocator, "Long", &text);
    defer std.testing.allocator.free(course.segments);
    try std.testing.expectEqual(@as(usize, 20), course.segments.len);
    try std.testing.expectEqual(@as(f64, 2000), course.distance_m);
}

/// The old way, one segment at a time: what binary search must agree with.
fn terrainAtLinear(course: Course, position_m: f64) Terrain {
    var gradient_pct: f64 = 0;
    for (course.segments) |segment| {
        if (segment.start_m <= position_m) gradient_pct = segment.gradient_pct;
    }
    return Terrain.of(gradient_pct);
}

test "binary search agrees with a linear scan at every boundary of Compile Pass" {
    const gpa = std.testing.allocator;
    const course = try parseCourse(gpa, "Compile Pass", compile_pass_text);
    defer gpa.free(course.segments);
    for ([_]f64{ -1, 0, 1, 3999.9, 4000, 4000.1, 5999.9, 6000, 7999.9, 8000, 12_499, 12_500, 20_000 }) |at_m| {
        try std.testing.expectEqual(terrainAtLinear(course, at_m), course.terrainAt(at_m));
    }
}

test "binary search agrees with a linear scan on a course of 1000 segments" {
    var segments: [1000]Segment = undefined;
    for (&segments, 0..) |*segment, i| {
        const gradients = [_]f64{ 0, 6, -6, 2 };
        segment.* = .{ .start_m = @floatFromInt(i * 10), .gradient_pct = gradients[i % 4] };
    }
    const course: Course = .{ .name = "Long", .distance_m = 10_000, .segments = &segments };
    var at_m: f64 = -5;
    while (at_m < 10_010) : (at_m += 2.5) {
        try std.testing.expectEqual(terrainAtLinear(course, at_m), course.terrainAt(at_m));
    }
}

test "the segment index: none before the start, the last past the end" {
    const segments = [_]Segment{ .{ .start_m = 0, .gradient_pct = 0 }, .{ .start_m = 100, .gradient_pct = 5 } };
    const course: Course = .{ .name = "Two", .distance_m = 200, .segments = &segments };
    try std.testing.expectEqual(@as(?usize, null), course.segmentAt(-1));
    try std.testing.expectEqual(@as(?usize, 0), course.segmentAt(99.9));
    try std.testing.expectEqual(@as(?usize, 1), course.segmentAt(100));
    try std.testing.expectEqual(@as(?usize, 1), course.segmentAt(500));
}

test "metres climbed between two points, from the prefix sums" {
    const gpa = std.testing.allocator;
    const course = try parseCourse(gpa, "Compile Pass", compile_pass_text);
    defer gpa.free(course.segments);
    const profile = try ClimbProfile.init(gpa, course);
    defer profile.deinit(gpa);
    try std.testing.expectApproxEqAbs(@as(f64, 120), profile.between(0, 12_500), 1e-9); // 2 km at 6 %
    try std.testing.expectApproxEqAbs(@as(f64, 60), profile.between(4500, 5500), 1e-9); // half the climb
    try std.testing.expectApproxEqAbs(@as(f64, 120), profile.between(3000, 7000), 1e-9); // the climb, and more
    try std.testing.expectApproxEqAbs(@as(f64, 0), profile.between(6500, 7000), 1e-9); // downhill climbs nothing
    try std.testing.expectApproxEqAbs(@as(f64, 30), profile.between(5500, 9000), 1e-9); // the last half km of it
}

test "a course's terrain kinds, as a set" {
    const gpa = std.testing.allocator;
    const pass = try parseCourse(gpa, "Compile Pass", compile_pass_text);
    defer gpa.free(pass.segments);
    const linker_loop = try parseCourse(gpa, "Linker Loop", linker_loop_text);
    defer gpa.free(linker_loop.segments);
    try std.testing.expectEqual(@as(usize, 3), pass.terrainKinds().count());
    const kinds = linker_loop.terrainKinds();
    try std.testing.expectEqual(@as(usize, 2), kinds.count());
    try std.testing.expect(!kinds.contains(.descent));
}
