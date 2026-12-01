//! The race: riders, the race itself, its events and marks, the order, the splits and the results.

const std = @import("std");

const Course = @import("course.zig").Course;
const Terrain = @import("course.zig").Terrain;
const compile_pass_text = @import("course.zig").compile_pass_text;
const ride = @import("ride");
const parseCourse = @import("course.zig").parseCourse;

pub const riders: u32 = 8;

// Each rider's speed on a flat road, in metres per second: rider A is the first, H the last.
pub const field_speeds_mps = [_]f64{ 10.0, 10.4, 9.8, 10.1, 9.6, 10.2, 9.9, 10.3 };

// ...and on a climb: the strongest climbers aren't the fastest on the flat (E climbs best, B worst).
pub const field_climb_mps = [_]f64{ 6.2, 5.6, 6.4, 6.0, 6.8, 5.8, 6.3, 5.9 };

// How far the race moves on each tick of the clock, in seconds.
const dt_s: f64 = 1.0;

/// One rider: everything about it in one place, instead of spread over parallel arrays.
/// Speed at each effort, 1 to 5, as a share of the rider's own speed.
const effort_factor = [5]f64{ 0.9, 0.95, 1.0, 1.05, 1.1 };
/// Energy won (+) or spent (-) each second at each effort: flat out empties a full tank in about a minute.
const energy_per_s = [5]f64{ 1.0, 0.5, 0, -0.5, -1.5 };

pub const Rider = struct {
    name: u8, // its letter, A to H
    speed_mps: f64,
    climb_mps: f64 = 6.0, // its speed on a climb
    position_m: f64 = 0, // a default: every rider starts at the line
    full_name: []const u8 = "", // its name on the roster (owned by whoever loaded the roster)
    last_m: f64 = 0, // where it was before the latest step (to see who has just crossed the line)
    effort: u8 = 3, // 1 (easy) to 5 (flat out); 3 is a steady effort that costs nothing
    energy: f64 = 100, // 0 to 100: efforts above steady spend it, below steady win it back
    stopped_s: u32 = 0, // seconds left standing still (after a puncture)
    computer: bool = false, // ridden by the game, not the player
    plan: Plan = .steady, // what it's doing (computer riders)
    keen: bool = false, // attacks on climbs (some riders are, each race)
    tactics: ?*const ride.Tactics = null, // a computer rider's tactics from a script, or null for the game's own
    puncture_in_s: ?u32 = null, // seconds until its next puncture (drawn when it's needed)

    /// Moves this rider on by `dt` seconds. It changes the rider, so it takes `*Rider`.
    pub fn advance(self: *Rider, dt: f64) void {
        self.position_m = advance_m(self.position_m, self.speed_mps, dt);
    }

    /// This rider's speed on `terrain`: a switch picks one for each kind.
    pub fn speedOn(self: Rider, terrain: Terrain) f64 {
        const base_mps = switch (terrain) {
            .flat => self.speed_mps,
            .climb => self.climb_mps,
            .descent => self.speed_mps * 1.4,
        };
        return base_mps * effort_factor[self.effort - 1];
    }

    /// `dt` seconds at this effort: energy spent (or won back), and at zero, the effort eases to steady.
    pub fn spend(self: *Rider, dt: f64) void {
        self.energy = std.math.clamp(self.energy + energy_per_s[self.effort - 1] * dt, 0, 100);
        if (self.energy == 0 and self.effort > 3) self.effort = 3;
    }

    /// Has this rider crossed the line? It only reads the rider, so it takes a `Rider`.
    pub fn finished(self: Rider, distance_m: f64) bool {
        return self.position_m >= distance_m;
    }
};

/// Where a rider is after `dt` seconds more at `speed_mps`.
fn advance_m(position_m: f64, speed_mps: f64, dt: f64) f64 {
    return position_m + speed_mps * dt;
}

/// Has a rider at `position_m` crossed the line at `distance_m`?
fn finished(position_m: f64, distance_m: f64) bool {
    return position_m >= distance_m;
}

/// How many whole seconds a rider at `speed_mps` needs to cover `distance_m` (a part-second counts).
fn secondsToFinish(distance_m: f64, speed_mps: f64) u32 {
    var position_m: f64 = 0;
    var seconds: u32 = 0;
    while (!finished(position_m, distance_m)) {
        position_m = advance_m(position_m, speed_mps, dt_s);
        seconds += 1;
    }
    return seconds;
}

/// Prints `seconds` as minutes and seconds, like 1:40. It writes through `w`, so a test can read what it wrote.
pub fn printTime(w: *std.Io.Writer, seconds: u32) !void {
    const minutes = seconds / 60; // whole minutes: integer division drops the rest
    const rest = seconds % 60; // what's left over
    try w.print("{d}:{d:0>2}", .{ minutes, rest });
}

/// Sorting order for rider indexes: further along first; level riders in letter order (so the order
/// never flickers between riders on the same metre).
pub fn aheadOf(field: []const Rider, a: usize, b: usize) bool {
    if (field[a].position_m != field[b].position_m) return field[a].position_m > field[b].position_m;
    return a < b;
}

/// The results, in race order: the place, the rider, and the time for those who finished or the gap to
/// the line for those who didn't.
pub fn printResults(w: *std.Io.Writer, race: *const Race) !void {
    try w.print("results:\n", .{});
    for (race.order, 1..) |index, place| {
        const rider = race.riders[index];
        try w.print("{d:>4}  {c}  {s:<10}", .{ place, rider.name, rider.full_name });
        // The time or the gap, written into a cell first so the next column lines up whatever its width.
        var cell_buf: [16]u8 = undefined;
        var cell: std.Io.Writer = .fixed(&cell_buf);
        if (rider.finished(race.course.distance_m)) {
            try printTime(&cell, race.clock_s);
        } else {
            try cell.print("+{d:.0} m", .{race.course.distance_m - rider.position_m});
        }
        try w.print("{s:<8}", .{cell.buffered()});
        if (race.splits.len > 0) {
            if (race.splits[index].best_s) |best_s| {
                try w.print("  fastest km ", .{});
                try printTime(w, best_s);
            }
        }
        try w.print("\n", .{});
    }
}

/// Where a rider was at one second.
const Sample = struct { clock_s: u32, position_m: f64 };

/// A rider's fastest kilometre, found with a sliding window over its recent seconds: the newest second
/// is the window's right end; the left end moves on while the window still covers a kilometre.
const Split = struct {
    window: std.Deque(Sample),
    best_s: ?u32 = null,

    pub fn init(self: *Split, buf: []Sample) void {
        self.* = .{ .window = .initBuffer(buf) };
    }

    pub fn add(self: *Split, clock_s: u32, position_m: f64) void {
        if (self.window.len == self.window.buffer.len) _ = self.window.popFront(); // no room: drop the oldest
        self.window.pushBackAssumeCapacity(.{ .clock_s = clock_s, .position_m = position_m });
        // Every oldest sample a full km behind the newest is a candidate; the last of them is the shortest.
        while (self.window.front()) |oldest| {
            if (position_m - oldest.position_m < 1000) break;
            const took_s = clock_s - oldest.clock_s;
            if (self.best_s == null or took_s < self.best_s.?) self.best_s = took_s;
            _ = self.window.popFront();
        }
    }
};

/// The kinds of mark on a course, in the order they're announced when two share a metre.
const MarkKind = enum { km, climb_start, climb_top, to_go };

/// A point on the course worth announcing when the leader reaches it.
const Mark = struct {
    at_m: f64,
    kind: MarkKind,

    /// What the mark says, written into `buf`.
    pub fn label(self: Mark, buf: []u8) []const u8 {
        return switch (self.kind) {
            .km => std.fmt.bufPrint(buf, "km {d:.0}", .{self.at_m / 1000}) catch "km",
            .climb_start => "foot of the climb",
            .climb_top => "top of the climb",
            .to_go => "1 km to go",
        };
    }

    /// Queue order: nearer first; at the same metre, by kind.
    pub fn nearer(_: void, a: Mark, b: Mark) std.math.Order {
        const by_distance = std.math.order(a.at_m, b.at_m);
        if (by_distance != .eq) return by_distance;
        return std.math.order(@backingInt(a.kind), @backingInt(b.kind));
    }
};

/// Marks waiting to be reached, nearest first.
const MarkQueue = std.PriorityQueue(Mark, void, Mark.nearer);

/// Every mark on `course`: each whole km, the foot and top of each climb, and 1 km to go. Pushed in
/// whatever order is easiest to find them; the queue sorts them out.
pub fn planMarks(gpa: std.mem.Allocator, course: Course) !MarkQueue {
    var marks: MarkQueue = .empty;
    errdefer marks.deinit(gpa);
    var km_m: f64 = 1000;
    while (km_m < course.distance_m) : (km_m += 1000) try marks.push(gpa, .{ .at_m = km_m, .kind = .km });
    for (course.segments, 0..) |segment, i| {
        if (Terrain.of(segment.gradient_pct) != .climb) continue;
        const end_m = if (i + 1 < course.segments.len) course.segments[i + 1].start_m else course.distance_m;
        try marks.push(gpa, .{ .at_m = segment.start_m, .kind = .climb_start });
        try marks.push(gpa, .{ .at_m = end_m, .kind = .climb_top });
    }
    if (course.distance_m > 1000) try marks.push(gpa, .{ .at_m = course.distance_m - 1000, .kind = .to_go });
    return marks;
}

/// Something that happened in the race. One value, one of several kinds, each with its own data:
/// a tagged union. A `switch` on it says what to do with each kind.
/// How long a puncture costs, in seconds.
const puncture_s = 20;

/// Does something with this chance (0: never, 1: always) happen this time?
pub fn happens(r: std.Random, chance: f64) bool {
    return r.float(f64) < chance;
}

// #region seconds-until
/// How many seconds pass before something with this chance each second happens (0: it happens this second). One
/// draw gives the same odds as asking `happens` every second: the chance of waiting `k` seconds is
/// (1 - chance)^k * chance, so k = log(u) / log(1 - chance) for a uniform u (a geometric distribution).
pub fn secondsUntil(r: std.Random, chance: f64) u32 {
    if (chance <= 0) return std.math.maxInt(u32); // never (as good as)
    if (chance >= 1) return 0;
    const u = 1 - r.float(f64); // in (0, 1]: log(0) would be minus infinity
    const k = @floor(@log(u) / @log(1 - chance));
    return if (k >= std.math.maxInt(u32)) std.math.maxInt(u32) else @intFromFloat(k);
}
// #endregion seconds-until

/// What a computer rider is doing. Each plan is an effort; the rules choose the plan.
pub const Plan = enum {
    steady,
    attack,
    recover,

    pub fn effort(self: Plan) u8 {
        return switch (self) {
            .steady => 3,
            .attack => 5,
            .recover => 2,
        };
    }
};

/// A computer rider's next plan, from how it feels and where it is. A few rules, in order: the first that
/// applies wins.
// #region scripted
/// A computer rider's next plan from a script: the race's view of the rider, handed to ride, and its answer back.
/// ride's terrains and plans are named as the game's are, so each converts by name.
fn scripted(tactics: *const ride.Tactics, rider: Rider, terrain: Terrain, to_go_m: f64) Plan {
    const plan = tactics.decide(.{
        .energy = rider.energy,
        .to_go = to_go_m,
        .terrain = std.meta.stringToEnum(ride.value.Terrain, @tagName(terrain)).?,
        .keen = rider.keen,
        .plan = std.meta.stringToEnum(ride.value.Plan, @tagName(rider.plan)).?,
    });
    return std.meta.stringToEnum(Plan, @tagName(plan)).?;
}
// #endregion scripted

pub fn choosePlan(rider: Rider, terrain: Terrain, to_go_m: f64) Plan {
    if (rider.energy < 20) return .recover; // empty: ease off
    if (rider.plan == .recover and rider.energy < 60) return .recover; // and stay easy until properly back
    if (to_go_m < 1000) return .attack; // the last kilometre: everyone goes
    if (terrain == .climb and rider.keen and rider.energy > 50) return .attack; // keen riders go uphill
    return .steady;
}

pub const Event = union(enum) {
    mark: Mark, // the leader passed a mark on the course
    new_leader: u8, // this rider took the lead
    finished: u8, // this rider crossed the line
    puncture: u8, // this rider punctured: 20 s standing still
};

/// A race: a course, eight riders and a clock. Everything the race loop needs, in one value.
pub const Race = struct {
    course: Course,
    riders: []Rider, // the field: not the race's own memory, a view of the caller's
    clock_s: u32 = 0,
    marks: MarkQueue = .empty, // the course's marks still ahead, nearest first
    order: []usize = &.{}, // rider indexes, leader first (once `trackOrder` has made room for them)
    splits: []Split = &.{}, // each rider's fastest km so far (once `trackSplits` has made room)
    led: std.DynamicBitSetUnmanaged = .{}, // one bit per rider: has it led? (once `trackLeaders` has made room)
    last_leader: usize = 0, // who led after the last step
    winner: ?u8 = null, // nobody yet: an optional is a value or null
    chance: ?std.Random = null, // where chance events come from; none, none happen
    puncture_chance: f64 = 1.0 / 20_000.0, // each rider, each second: about one puncture every two races

    /// A race on `course` with these riders: any number, as long as there's one. The race changes them
    /// (they move), and the caller keeps owning them.
    pub fn fromField(course: Course, field: []Rider) error{NoRiders}!Race {
        if (field.len == 0) return error.NoRiders;
        return .{ .course = course, .riders = field };
    }

    /// A race on `course` with a rider in each place of `field`, at these speeds on the flat and on
    /// climbs (riders without speeds of their own ride at 10 m/s on the flat and 6 m/s on climbs).
    pub fn init(field: []Rider, course: Course, speeds_mps: []const f64, climbs_mps: []const f64) Race {
        for (field, 0..) |*rider, i| {
            const speed_mps = if (i < speeds_mps.len) speeds_mps[i] else 10.0;
            const climb_mps = if (i < climbs_mps.len) climbs_mps[i] else 6.0;
            rider.* = .{ .name = riderName(i), .speed_mps = speed_mps, .climb_mps = climb_mps };
        }
        return .{ .course = course, .riders = field };
    }

    /// One tick of the clock: everyone moves on at its own speed for the terrain under its wheels.
    /// Returns what happened, written into `events` (the caller's buffer; a slice of it comes back).
    pub fn step(self: *Race, events: []Event) []Event {
        var n: usize = 0;
        for (self.riders) |*rider| {
            rider.last_m = rider.position_m;
            if (rider.stopped_s > 0) { // fixing a puncture: standing still
                rider.stopped_s -= 1;
                continue;
            }
            // #region puncture
            // One draw says how many seconds until this rider's next puncture, instead of a draw every second.
            if (self.chance) |r| if (!rider.finished(self.course.distance_m)) {
                const in_s = rider.puncture_in_s orelse secondsUntil(r, self.puncture_chance);
                rider.puncture_in_s = in_s -| 1;
                if (in_s == 0 and n < events.len) {
                    rider.puncture_in_s = null; // the next one is drawn when it's back on the road
                    rider.stopped_s = puncture_s - 1; // this second, and 19 more
                    events[n] = .{ .puncture = rider.name };
                    n += 1;
                    continue;
                }
            };
            // #endregion puncture
            const terrain = self.course.terrainAt(rider.position_m); // looked up once: the profile found it twice
            if (rider.computer) {
                const to_go_m = self.course.distance_m - rider.position_m;
                rider.plan = if (rider.tactics) |t| scripted(t, rider.*, terrain, to_go_m) else choosePlan(rider.*, terrain, to_go_m);
                rider.effort = rider.plan.effort();
            }
            const speed_mps = rider.speedOn(terrain);
            rider.position_m = advance_m(rider.position_m, speed_mps, dt_s);
            rider.spend(dt_s);
        }
        self.clock_s += 1;
        // Riders rarely swap places in one second, so the order is nearly sorted already: insertion sort
        // only has to move the few who changed places.
        std.sort.insertion(usize, self.order, self.riders, aheadOf);
        if (self.splits.len > 0) {
            for (self.splits, self.riders) |*split, rider| split.add(self.clock_s, rider.position_m);
        }
        const first = self.leader();
        if (self.led.bit_length > 0) self.led.set(first); // setting a bit that's already set changes nothing
        if (first != self.last_leader and n < events.len) {
            events[n] = .{ .new_leader = self.riders[first].name };
            n += 1;
            self.last_leader = first;
        }
        // Every mark the leader has reached, nearest first: the queue always hands out the smallest.
        while (self.marks.peek()) |mark| {
            if (mark.at_m > self.riders[first].position_m or n == events.len) break;
            events[n] = .{ .mark = self.marks.pop().? };
            n += 1;
        }
        for (self.riders) |rider| {
            if (rider.last_m < self.course.distance_m and rider.finished(self.course.distance_m)) {
                if (self.winner == null) self.winner = rider.name; // the first across the line
                if (n < events.len) {
                    events[n] = .{ .finished = rider.name };
                    n += 1;
                }
            }
        }
        return events[0..n];
    }

    /// Starts keeping the race order: room for one index per rider, in letter order to begin with.
    /// Form of the day: each rider's speeds scaled by a random factor from 0.96 to 1.04, from `r`.
    /// The same random source (the same seed) gives the same form, so a race can be replayed.
    pub fn applyForm(self: *Race, r: std.Random) void {
        for (self.riders) |*rider| {
            const form = 0.96 + r.float(f64) * 0.08; // float: from 0 up to (not including) 1
            rider.speed_mps *= form;
            rider.climb_mps *= form;
            rider.keen = happens(r, 0.4); // and its mood: about 4 riders in 10 attack on climbs today
        }
    }

    pub fn trackOrder(self: *Race, gpa: std.mem.Allocator) !void {
        self.order = try gpa.alloc(usize, self.riders.len);
        for (self.order, 0..) |*place, i| place.* = i;
    }

    /// Starts timing everyone's fastest km: a window of up to 256 seconds per rider (a rider slower than
    /// 1000 m in 256 s, under 4 m/s, gets no fastest km).
    pub fn trackSplits(self: *Race, gpa: std.mem.Allocator) !void {
        const samples = try gpa.alloc(Sample, self.riders.len * 256);
        errdefer gpa.free(samples);
        self.splits = try gpa.alloc(Split, self.riders.len);
        for (self.splits, self.riders, 0..) |*split, rider, i| {
            split.init(samples[i * 256 ..][0..256]);
            split.add(self.clock_s, rider.position_m); // where it starts
        }
    }

    /// Starts remembering who has led: one bit per rider, all clear.
    pub fn trackLeaders(self: *Race, gpa: std.mem.Allocator) !void {
        self.led = try .initEmpty(gpa, self.riders.len);
    }

    /// Which rider is furthest along.
    pub fn leader(self: *const Race) usize {
        return leaderOf(self.riders);
    }

    /// The rider with this letter, or null if there's none. A pointer, so the caller can change it.
    pub fn riderNamed(self: *Race, name: u8) ?*Rider {
        for (self.riders) |*rider| {
            if (rider.name == name) return rider;
        }
        return null;
    }

    /// The race is over when the leader crosses the line.
    pub fn done(self: *const Race) bool {
        return self.riders[self.leader()].finished(self.course.distance_m);
    }
};

/// Moves every rider on by `dt` seconds, each at its own speed. `field` is a slice it can change.
fn advanceAll(field: []Rider, dt: f64) void {
    for (field) |*rider| rider.advance(dt);
}

/// Which rider is furthest along (its index: 0 is A).
pub fn leaderOf(field: []const Rider) usize {
    var best: usize = 0;
    for (field, 0..) |rider, i| {
        if (rider.position_m > field[best].position_m) best = i;
    }
    return best;
}

/// A rider's letter: 0 is A, 1 is B, and so on.
pub fn riderName(i: usize) u8 {
    return 'A' + @as(u8, @intCast(i));
}

test "a rider at 10 m/s covers 10 m in a second" {
    try std.testing.expectEqual(@as(f64, 10), advance_m(0, 10, 1));
}

test "advance adds to where the rider already is" {
    try std.testing.expectEqual(@as(f64, 125), advance_m(100, 12.5, 2));
}

test "a rider at the line has finished" {
    try std.testing.expect(finished(12_500, 12_500));
    try std.testing.expect(!finished(12_499.9, 12_500));
}

test "12.5 km at 10 m/s takes 1250 s" {
    try std.testing.expectEqual(@as(u32, 1250), secondsToFinish(12_500, 10));
}

test "a part-second still counts as a second" {
    try std.testing.expectEqual(@as(u32, 4), secondsToFinish(100, 30));
}

test "times print as minutes and seconds" {
    var buf: [32]u8 = undefined;
    var w: std.Io.Writer = .fixed(&buf);
    try printTime(&w, 100);
    try std.testing.expectEqualStrings("1:40", w.buffered());
    w = .fixed(&buf);
    try printTime(&w, 65);
    try std.testing.expectEqualStrings("1:05", w.buffered());
    w = .fixed(&buf);
    try printTime(&w, 3605);
    try std.testing.expectEqualStrings("60:05", w.buffered());
}

/// Test helper: riders named A, B, ... at these positions (in `buf`).
pub fn ridersAt(buf: []Rider, positions_m: []const f64) []Rider {
    for (buf[0..positions_m.len], positions_m, 0..) |*rider, position_m, i| {
        rider.* = .{ .name = riderName(i), .speed_mps = 10, .position_m = position_m };
    }
    return buf[0..positions_m.len];
}

test "everyone moves at their own speed" {
    var field = [_]Rider{ .{ .name = 'A', .speed_mps = 10 }, .{ .name = 'B', .speed_mps = 12 } };
    advanceAll(&field, 1);
    try std.testing.expectEqual(@as(f64, 10), field[0].position_m);
    try std.testing.expectEqual(@as(f64, 12), field[1].position_m);
}

test "the leader is the furthest along" {
    var buf: [8]Rider = undefined;
    try std.testing.expectEqual(@as(usize, 1), leaderOf(ridersAt(&buf, &.{ 3, 9, 4 })));
}

test "a rider moves at its own speed" {
    var rider: Rider = .{ .name = 'A', .speed_mps = 10.4 };
    rider.advance(1);
    try std.testing.expectEqual(@as(f64, 10.4), rider.position_m);
}

test "a new rider starts at the line" {
    const rider: Rider = .{ .name = 'B', .speed_mps = 9.8 };
    try std.testing.expectEqual(@as(f64, 0), rider.position_m);
    try std.testing.expect(!rider.finished(12_500));
}

const test_course: Course = .{ .name = "Test Loop", .distance_m = 100 };

test "a new race has everyone at the start" {
    var field: [8]Rider = undefined;
    const race = Race.init(&field, test_course, &field_speeds_mps, &field_climb_mps);
    for (race.riders) |rider| try std.testing.expectEqual(@as(f64, 0), rider.position_m);
    try std.testing.expectEqual(@as(u32, 0), race.clock_s);
}

test "after one step everyone has moved by their speed" {
    var field: [8]Rider = undefined;
    var race = Race.init(&field, test_course, &.{ 10, 12 }, &.{});
    var buf: [16]Event = undefined;
    _ = race.step(&buf);
    try std.testing.expectEqual(@as(f64, 10), race.riders[0].position_m);
    try std.testing.expectEqual(@as(f64, 12), race.riders[1].position_m);
    try std.testing.expectEqual(@as(u32, 1), race.clock_s);
}

test "the race is done when the leader is exactly on the line" {
    var field: [8]Rider = undefined;
    var race = Race.init(&field, test_course, &.{ 10, 12 }, &.{});
    race.riders[1].position_m = 100;
    try std.testing.expect(race.done());
    race.riders[1].position_m = 99.9;
    try std.testing.expect(!race.done());
}

test "riders without speeds of their own ride at 10 m/s, and climb at 6" {
    var field: [8]Rider = undefined;
    const race = Race.init(&field, test_course, &.{12}, &.{});
    try std.testing.expectEqual(@as(f64, 12), race.riders[0].speed_mps);
    try std.testing.expectEqual(@as(f64, 10), race.riders[7].speed_mps);
    try std.testing.expectEqual(@as(f64, 6), race.riders[7].climb_mps);
}

test "each rider climbs at its own speed" {
    const rider: Rider = .{ .name = 'E', .speed_mps = 9.6, .climb_mps = 6.8 };
    try std.testing.expectEqual(@as(f64, 9.6), rider.speedOn(.flat));
    try std.testing.expectEqual(@as(f64, 6.8), rider.speedOn(.climb));
    try std.testing.expectApproxEqAbs(@as(f64, 13.44), rider.speedOn(.descent), 1e-9);
}

/// Test helper: does `events` hold `want`?
fn hasEvent(events: []const Event, want: Event) bool {
    for (events) |event| {
        if (std.meta.eql(event, want)) return true;
    }
    return false;
}

test "a step that passes a km marker reports it" {
    var field: [8]Rider = undefined;
    const course: Course = .{ .name = "Test Loop", .distance_m = 2500 };
    var race = Race.init(&field, course, &.{1000}, &.{});
    race.marks = try planMarks(std.testing.allocator, course);
    defer race.marks.deinit(std.testing.allocator);
    var buf: [16]Event = undefined;
    try std.testing.expect(hasEvent(race.step(&buf), .{ .mark = .{ .at_m = 1000, .kind = .km } }));
}

test "a new leader is reported once" {
    var field: [8]Rider = undefined;
    var race = Race.init(&field, test_course, &.{ 10, 12 }, &.{});
    var buf: [16]Event = undefined;
    try std.testing.expect(hasEvent(race.step(&buf), .{ .new_leader = 'B' }));
    try std.testing.expect(!hasEvent(race.step(&buf), .{ .new_leader = 'B' }));
}

test "a finisher is reported once" {
    var field: [8]Rider = undefined;
    var race = Race.init(&field, .{ .name = "Short", .distance_m = 15 }, &.{10}, &.{});
    var buf: [16]Event = undefined;
    try std.testing.expect(!hasEvent(race.step(&buf), .{ .finished = 'A' }));
    try std.testing.expect(hasEvent(race.step(&buf), .{ .finished = 'A' }));
    try std.testing.expect(!hasEvent(race.step(&buf), .{ .finished = 'A' }));
}

test "no winner until someone finishes" {
    var field: [8]Rider = undefined;
    var race = Race.init(&field, .{ .name = "Short", .distance_m = 15 }, &.{10}, &.{});
    var buf: [16]Event = undefined;
    _ = race.step(&buf);
    try std.testing.expectEqual(@as(?u8, null), race.winner);
    _ = race.step(&buf);
    try std.testing.expectEqual(@as(?u8, 'A'), race.winner);
}

test "an unknown rider name gives null" {
    var field: [8]Rider = undefined;
    var race = Race.init(&field, test_course, &.{}, &.{});
    try std.testing.expect(race.riderNamed('Z') == null);
}

test "a known name finds that rider" {
    var field: [8]Rider = undefined;
    var race = Race.init(&field, test_course, &.{ 10, 12, 9 }, &.{});
    const rider = race.riderNamed('C') orelse return error.TestExpectedRider;
    try std.testing.expectEqual(@as(f64, 9), rider.speed_mps);
}

test "a race needs at least one rider" {
    var none: [0]Rider = .{};
    try std.testing.expectError(error.NoRiders, Race.fromField(test_course, &none));
}

test "marks come out in distance order, whatever order they went in" {
    const gpa = std.testing.allocator;
    var marks: MarkQueue = .empty;
    defer marks.deinit(gpa);
    try marks.push(gpa, .{ .at_m = 3000, .kind = .km });
    try marks.push(gpa, .{ .at_m = 6000, .kind = .climb_top });
    try marks.push(gpa, .{ .at_m = 1000, .kind = .km });
    try std.testing.expectEqual(@as(f64, 1000), marks.pop().?.at_m);
    try std.testing.expectEqual(@as(f64, 3000), marks.pop().?.at_m);
    try std.testing.expectEqual(@as(f64, 6000), marks.pop().?.at_m);
    try std.testing.expect(marks.pop() == null);
}

test "two marks at the same metre come out in a fixed order" {
    const gpa = std.testing.allocator;
    var marks: MarkQueue = .empty;
    defer marks.deinit(gpa);
    try marks.push(gpa, .{ .at_m = 4000, .kind = .climb_start });
    try marks.push(gpa, .{ .at_m = 4000, .kind = .km });
    try std.testing.expectEqual(MarkKind.km, marks.pop().?.kind);
    try std.testing.expectEqual(MarkKind.climb_start, marks.pop().?.kind);
}

test "Compile Pass is marked: every km, the climb, and 1 km to go" {
    const gpa = std.testing.allocator;
    const course = try parseCourse(gpa, "Compile Pass", compile_pass_text);
    defer gpa.free(course.segments);
    var marks = try planMarks(gpa, course);
    defer marks.deinit(gpa);
    try std.testing.expectEqual(@as(usize, 12 + 2 + 1), marks.count());
}

test "a step past two marks reports both" {
    var field: [8]Rider = undefined;
    const course: Course = .{ .name = "Test Loop", .distance_m = 5000 };
    var race = Race.init(&field, course, &.{2100}, &.{});
    race.marks = try planMarks(std.testing.allocator, course);
    defer race.marks.deinit(std.testing.allocator);
    var buf: [16]Event = undefined;
    const events = race.step(&buf);
    try std.testing.expect(hasEvent(events, .{ .mark = .{ .at_m = 1000, .kind = .km } }));
    try std.testing.expect(hasEvent(events, .{ .mark = .{ .at_m = 2000, .kind = .km } }));
}

test "a mark's label says what it is" {
    var buf: [24]u8 = undefined;
    try std.testing.expectEqualStrings("km 7", (Mark{ .at_m = 7000, .kind = .km }).label(&buf));
    try std.testing.expectEqualStrings("1 km to go", (Mark{ .at_m = 11500, .kind = .to_go }).label(&buf));
}

test "riders level on the road keep letter order" {
    var field: [8]Rider = undefined;
    var race = Race.init(&field, test_course, &.{ 10, 10, 12 }, &.{});
    try race.trackOrder(std.testing.allocator);
    defer std.testing.allocator.free(race.order);
    var events: [16]Event = undefined;
    _ = race.step(&events);
    try std.testing.expectEqual(@as(usize, 2), race.order[0]); // C, at 12 m/s, leads
    try std.testing.expectEqual(@as(usize, 0), race.order[1]); // then A and B, level, A first
    try std.testing.expectEqual(@as(usize, 1), race.order[2]);
}

test "the results list every rider once, leader first" {
    var field: [8]Rider = undefined;
    var race = Race.init(&field, test_course, &.{ 10, 12, 9 }, &.{});
    try race.trackOrder(std.testing.allocator);
    defer std.testing.allocator.free(race.order);
    var events: [16]Event = undefined;
    while (!race.done()) _ = race.step(&events);
    var buf: [1024]u8 = undefined;
    var w: std.Io.Writer = .fixed(&buf);
    try printResults(&w, &race);
    try std.testing.expect(std.mem.startsWith(u8, w.buffered(), "results:\n   1  B "));
    try std.testing.expectEqual(@as(usize, 1 + 8), std.mem.count(u8, w.buffered(), "\n"));
}

test "a rider's fastest kilometre, from a window over its seconds" {
    var split: Split = undefined;
    var samples: [256]Sample = undefined;
    split.init(&samples);
    // 10 m/s for 100 s, then 20 m/s for 100 s: the fastest km is at 20 m/s, 50 s.
    var position_m: f64 = 0;
    for (1..201) |second| {
        position_m += if (second <= 100) 10 else 20;
        split.add(@intCast(second), position_m);
    }
    try std.testing.expectEqual(@as(?u32, 50), split.best_s);
}

test "no fastest kilometre until a kilometre has been ridden" {
    var split: Split = undefined;
    var samples: [256]Sample = undefined;
    split.init(&samples);
    for (1..90) |second| split.add(@intCast(second), @as(f64, @floatFromInt(second)) * 10);
    try std.testing.expectEqual(@as(?u32, null), split.best_s);
}

test "effort changes your speed, from 0.9 to 1.1 times" {
    var rider: Rider = .{ .name = 'A', .speed_mps = 10 };
    try std.testing.expectApproxEqAbs(@as(f64, 10), rider.speedOn(.flat), 1e-9);
    rider.effort = 5;
    try std.testing.expectApproxEqAbs(@as(f64, 11), rider.speedOn(.flat), 1e-9);
    rider.effort = 1;
    try std.testing.expectApproxEqAbs(@as(f64, 9), rider.speedOn(.flat), 1e-9);
}

test "the top effort burns energy, and at zero you have to ease off" {
    var rider: Rider = .{ .name = 'A', .speed_mps = 10, .effort = 5 };
    var seconds: u32 = 0;
    while (rider.effort == 5) : (seconds += 1) rider.spend(1);
    try std.testing.expectEqual(@as(u8, 3), rider.effort);
    try std.testing.expectEqual(@as(f64, 0), rider.energy);
    try std.testing.expect(seconds > 30 and seconds < 120); // long enough to matter, short enough to choose when
}

test "easing off brings energy back, and a steady effort keeps it" {
    var rider: Rider = .{ .name = 'A', .speed_mps = 10, .energy = 50, .effort = 1 };
    rider.spend(10);
    try std.testing.expect(rider.energy > 50);
    rider.effort = 3;
    const before = rider.energy;
    rider.spend(10);
    try std.testing.expectEqual(before, rider.energy);
}

test "one seed, one form: the same race twice" {
    var a_field: [8]Rider = undefined;
    var b_field: [8]Rider = undefined;
    var a = Race.init(&a_field, test_course, &field_speeds_mps, &field_climb_mps);
    var b = Race.init(&b_field, test_course, &field_speeds_mps, &field_climb_mps);
    var a_prng: std.Random.DefaultPrng = .init(42);
    var b_prng: std.Random.DefaultPrng = .init(42);
    a.applyForm(a_prng.random());
    b.applyForm(b_prng.random());
    for (a.riders, b.riders) |x, y| try std.testing.expectEqual(x.speed_mps, y.speed_mps);
}

test "two seeds, two different forms" {
    var a_field: [8]Rider = undefined;
    var b_field: [8]Rider = undefined;
    var a = Race.init(&a_field, test_course, &field_speeds_mps, &field_climb_mps);
    var b = Race.init(&b_field, test_course, &field_speeds_mps, &field_climb_mps);
    var a_prng: std.Random.DefaultPrng = .init(1);
    var b_prng: std.Random.DefaultPrng = .init(2);
    a.applyForm(a_prng.random());
    b.applyForm(b_prng.random());
    try std.testing.expect(a.riders[0].speed_mps != b.riders[0].speed_mps);
}

test "form stays within 4% of a rider's own speed" {
    for (0..100) |seed| {
        var field: [8]Rider = undefined;
        var race = Race.init(&field, test_course, &field_speeds_mps, &field_climb_mps);
        var prng: std.Random.DefaultPrng = .init(seed);
        race.applyForm(prng.random());
        for (race.riders, field_speeds_mps) |rider, base_mps| {
            try std.testing.expect(rider.speed_mps >= base_mps * 0.96 and rider.speed_mps <= base_mps * 1.04);
        }
    }
}

test "a puncture stops a rider for 20 seconds, and is reported once" {
    var field: [1]Rider = undefined;
    var race = Race.init(&field, .{ .name = "Long", .distance_m = 10_000 }, &.{10}, &.{});
    var prng: std.Random.DefaultPrng = .init(1);
    race.chance = prng.random();
    race.puncture_chance = 1; // certain, for the test
    var events: [16]Event = undefined;
    try std.testing.expect(hasEvent(race.step(&events), .{ .puncture = 'A' }));
    race.puncture_chance = 0;
    for (0..19) |_| try std.testing.expect(!hasEvent(race.step(&events), .{ .puncture = 'A' }));
    try std.testing.expectEqual(@as(f64, 0), race.riders[0].position_m); // 20 seconds standing still
    _ = race.step(&events);
    try std.testing.expectEqual(@as(f64, 10), race.riders[0].position_m); // then on again
}

test "a chance of 1 in 100 comes up about 1 time in 100" {
    var prng: std.Random.DefaultPrng = .init(7);
    const r = prng.random();
    var hits: u32 = 0;
    for (0..100_000) |_| {
        if (happens(r, 0.01)) hits += 1;
    }
    try std.testing.expect(hits > 900 and hits < 1100);
}

test "one draw for the wait gives the same odds as a draw every second" {
    var prng: std.Random.DefaultPrng = .init(7);
    var total: u64 = 0;
    for (0..10_000) |_| total += secondsUntil(prng.random(), 0.01);
    // the average wait before a 1-in-100 chance comes up: (1 - 0.01) / 0.01 = 99 seconds
    const mean = @as(f64, @floatFromInt(total)) / 10_000;
    try std.testing.expect(mean > 95 and mean < 103);
    try std.testing.expectEqual(@as(u32, 0), secondsUntil(prng.random(), 1));
    try std.testing.expectEqual(std.math.maxInt(u32), secondsUntil(prng.random(), 0));
}

test "no random source, no punctures" {
    var field: [1]Rider = undefined;
    var race = Race.init(&field, test_course, &.{10}, &.{});
    race.puncture_chance = 1;
    var events: [16]Event = undefined;
    try std.testing.expect(!hasEvent(race.step(&events), .{ .puncture = 'A' }));
}

test "tired riders recover, and keep recovering until they're back to 60" {
    var rider: Rider = .{ .name = 'B', .speed_mps = 10, .energy = 15 };
    try std.testing.expectEqual(Plan.recover, choosePlan(rider, .flat, 5000));
    rider.plan = .recover;
    rider.energy = 45;
    try std.testing.expectEqual(Plan.recover, choosePlan(rider, .flat, 5000)); // not yet
    rider.energy = 65;
    try std.testing.expectEqual(Plan.steady, choosePlan(rider, .flat, 5000));
}

test "everyone with energy attacks in the last kilometre" {
    const rider: Rider = .{ .name = 'B', .speed_mps = 10, .energy = 40 };
    try std.testing.expectEqual(Plan.attack, choosePlan(rider, .flat, 800));
}

test "only keen riders attack on a climb, and only with the energy for it" {
    var rider: Rider = .{ .name = 'B', .speed_mps = 10, .energy = 80 };
    try std.testing.expectEqual(Plan.steady, choosePlan(rider, .climb, 5000));
    rider.keen = true;
    try std.testing.expectEqual(Plan.attack, choosePlan(rider, .climb, 5000));
    rider.energy = 45;
    try std.testing.expectEqual(Plan.steady, choosePlan(rider, .climb, 5000));
}

test "a seeded race with computer riders: same seed, same race; effort and energy stay in range" {
    var ends: [2][8]f64 = undefined;
    for (&ends) |*end| {
        var field: [8]Rider = undefined;
        var race = Race.init(&field, .{ .name = "Test", .distance_m = 5000, .segments = &.{ .{ .start_m = 0, .gradient_pct = 0 }, .{ .start_m = 2000, .gradient_pct = 6 } } }, &field_speeds_mps, &field_climb_mps);
        var prng: std.Random.DefaultPrng = .init(99);
        race.applyForm(prng.random());
        race.chance = prng.random();
        for (race.riders) |*rider| rider.computer = true;
        var events: [16]Event = undefined;
        while (!race.done()) {
            _ = race.step(&events);
            for (race.riders) |rider| {
                try std.testing.expect(rider.effort >= 1 and rider.effort <= 5);
                try std.testing.expect(rider.energy >= 0 and rider.energy <= 100);
            }
        }
        for (end, race.riders) |*e, rider| e.* = rider.position_m;
    }
    try std.testing.expectEqualSlices(f64, &ends[0], &ends[1]);
}
