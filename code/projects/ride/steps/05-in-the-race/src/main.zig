//! The game: asks its questions, plans the season, and races it. Everything else is in the other files.

const std = @import("std");
const build_options = @import("build_options");
const paceKmh = @import("sim").pace.paceKmh;
const formatPace = @import("sim").pace.formatPace;
const results = @import("sim").results;
const builtin_courses = @import("builtin_courses"); // generated while building, from the courses folder
const courseFromFile = @import("sim").course_files.courseFromFile;

/// The help text: a file next to this one, built into the program. Edit help.txt, rebuild, and it's in.
const help = @embedFile("help.txt");

const ClimbProfile = @import("sim").course.ClimbProfile;
const CoursePlan = @import("sim").course.CoursePlan;
const loadCourses = @import("sim").course_files.loadCourses;
const save = @import("sim").save;
const best_times = @import("sim").best;
const Terrain = @import("sim").course.Terrain;
const compile_pass_text = @import("sim").course.compile_pass_text;
const course_name = @import("sim").course.course_name;
const distance_km = @import("sim").course.distance_km;
const linker_loop_text = @import("sim").course.linker_loop_text;
const parseCourse = @import("sim").course.parseCourse;
const speedFor = @import("sim").course.speedFor;
const CourseMap = @import("sim").map.CourseMap;
const fewestRoads = @import("sim").map.fewestRoads;
const map_roads = @import("sim").map.map_roads;
const printRoute = @import("sim").map.printRoute;
const routeCourseText = @import("sim").map.routeCourseText;
const shortestRoute = @import("sim").map.shortestRoute;
const Event = @import("sim").race.Event;
const Race = @import("sim").race.Race;
const Rider = @import("sim").race.Rider;
const planMarks = @import("sim").race.planMarks;
const printResults = @import("sim").race.printResults;
const printTime = @import("sim").race.printTime;
const riderName = @import("sim").race.riderName;
const riders = @import("sim").race.riders;
const Feed = @import("sim").text.Feed;
const FeedLine = @import("sim").text.FeedLine;
const Horspool = @import("sim").text.Horspool;
const editDistance = @import("sim").text.editDistance;
const feed_size = @import("sim").text.feed_size;
const wrap = @import("sim").text.wrap;
const askLine = @import("input.zig").askLine;
const askLineAlloc = @import("input.zig").askLineAlloc;
const pickRider = @import("input.zig").pickRider;
const pickRiderByName = @import("input.zig").pickRiderByName;
const riderNames = @import("input.zig").riderNames;
const drawFrame = @import("road.zig").drawFrame;
const Screen = @import("screen.zig").Screen;
const terminal = @import("terminal.zig");
const keyboard = @import("keys.zig");
const RaceClock = @import("loop.zig").RaceClock;
const loadField = @import("sim").field.loadField;
const roster_text = @import("sim").field.roster_text;
const parseUnlocks = @import("sim").season.parseUnlocks;
const Unlock = @import("sim").season.Unlock;
const seasonOrder = @import("sim").season.seasonOrder;
const unlocks_text = @import("sim").season.unlocks_text;

// The game's files' tests run with `zig build test`, along with the sim module's (build.zig runs both).
test {
    _ = @import("road.zig");
    _ = @import("input.zig");
    _ = @import("screen.zig");
    _ = @import("terminal.zig");
    _ = @import("keys.zig");
    _ = @import("loop.zig");
}

pub fn main(init: std.process.Init) !void {
    // Text goes to the terminal through a writer. It collects text in a buffer...
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len > 1 and std.mem.eql(u8, args[1], "--help")) {
        try out.writeAll(help);
        return out.flush();
    }
    // #region version
    if (args.len > 1 and std.mem.eql(u8, args[1], "--version")) {
        try out.print("tour {s}\n", .{build_options.version});
        return out.flush();
    }
    // #endregion version

    // What the player types comes in through a reader, with its own buffer: one answer at a time.
    var in_buffer: [64]u8 = undefined;
    var stdin: std.Io.File.Reader = .init(.stdin(), init.io, &in_buffer);
    const in = &stdin.interface;
    // Problems go to stderr, not stdout: the race is the program's output, a note about your answer isn't.
    var err_buffer: [256]u8 = undefined;
    var stderr: std.Io.File.Writer = .init(.stderr(), init.io, &err_buffer);
    const err = &stderr.interface;

    try raceCard(out);

    // The player's name can be any length, so it can't live in a fixed buffer: it's allocated, and
    // whoever allocates frees. `init.gpa` is the program's general-purpose allocator.
    const gpa = init.gpa;
    const typed_name = try askLineAlloc(gpa, in, out, "Your name? ");
    defer if (typed_name) |n| gpa.free(n); // runs when main ends, however it ends
    const player = if (typed_name) |n| (if (n.len > 0) n else "Player") else "Player";

    // Which rider is the player? No answer (or one too long for the buffer) means rider A.
    const answer = askLine(in, out, "Which rider are you (A-H, or a name)? ") catch |e| switch (e) {
        error.StreamTooLong => blk: {
            try err.print("note: that answer is too long for {d} bytes; you're rider A\n", .{in_buffer.len});
            try err.flush();
            break :blk null;
        },
        else => return e,
    };
    // A letter picks a rider; so does a name, or the start of one, found in a trie of the roster's names.
    var names = try riderNames(gpa);
    defer names.deinit(gpa);
    var you = pickRider(answer);
    if (answer) |typed| if (typed.len > 1) {
        if (pickRiderByName(&names, typed)) |letter| {
            you = letter;
        } else {
            try err.print("note: no one rider's name starts \"{s}\"; you're rider A\n", .{typed});
            try err.flush();
        }
    };
    const you_index: usize = you - 'A';
    // Positional arguments: {0s} is the first value, used twice; {1c} the second.
    try out.print("Good luck, {0s}! {0s} rides as {1c} today.\n", .{ player, you });

    // Watch the race live only on a real terminal (not when the output goes to a file or a pipe, or in CI).
    // On Windows, escape codes may need switching on; if they can't be, fall back to plain lines.
    const live: ?std.Io = if (try std.Io.File.stdout().isTty(init.io) and try std.Io.File.stdin().isTty(init.io)) blk: {
        std.Io.File.stdout().enableAnsiEscapeCodes(init.io) catch break :blk null;
        break :blk init.io;
    } else null;

    // The road decides how fast you go.
    try out.print("flat road:  {d:.0} m/s\n", .{speedFor(Terrain.of(0))});
    try out.print("5% climb:   {d:.0} m/s\n", .{speedFor(Terrain.of(5))});
    try out.print("5% descent: {d:.0} m/s\n", .{speedFor(Terrain.of(-5))});

    // Wins per rider name, kept across races: a hash map from name to count. It owns copies of the names,
    // because each race's field (and the names in it) is freed when the race ends.
    var standings: Standings = .empty;
    defer freeStandings(gpa, &standings);
    // Last time's season, if there is one: the standings carry on from where they were.
    var races_done: u32 = 0;
    const saved = save.loadSeason(init.arena.allocator(), init.io, std.Io.Dir.cwd()) catch |e| blk: {
        try err.print("note: the save file can't be used ({s}); starting a new season\n", .{@errorName(e)});
        try err.flush();
        break :blk null;
    };
    if (saved) |season| {
        races_done = season.races;
        for (season.wins) |win| {
            const key = try gpa.dupe(u8, win.name);
            errdefer gpa.free(key);
            try standings.put(gpa, key, win.wins);
        }
        try out.print("welcome back: {d} races so far\n", .{races_done});
        try printStandings(gpa, out, &standings);
    }
    var bests: std.ArrayList(best_times.Best) = .empty; // in init.arena: kept until the end
    const loaded_bests = best_times.loadBests(init.arena.allocator(), init.io, std.Io.Dir.cwd()) catch |e| blk: {
        try err.print("note: the best times can't be used ({s}); starting afresh\n", .{@errorName(e)});
        try err.flush();
        break :blk &.{};
    };
    try bests.appendSlice(init.arena.allocator(), loaded_bests);
    // Every race's result, in an SQLite database next to the game. Without it the game still plays.
    var db: ?results.Db = results.open("tour.db") catch |e| blk: {
        try err.print("note: the results database can't be opened ({s}); results won't be kept\n", .{@errorName(e)});
        try err.flush();
        break :blk null;
    };
    defer if (db) |*d| results.close(d);

    // A third course, planned on the map: the shortest route from the start to the finish.
    var map = try CourseMap.init(gpa, &map_roads);
    defer map.deinit(gpa);
    const route = (try shortestRoute(gpa, &map, .start, .finish)).?; // the map has a route: it's ours
    defer gpa.free(route);
    const fewest = (try fewestRoads(gpa, &map, .start, .finish)).?;
    defer gpa.free(fewest);
    const route_text = try routeCourseText(gpa, &map, route);
    defer gpa.free(route_text);
    try out.print("Route Planner: ", .{});
    try printRoute(out, route);
    try out.print(" (fewest roads: ", .{});
    try printRoute(out, fewest);
    try out.print(")\n", .{});
    // The courses come from the `courses` folder next to the game; without one, the two built in. They live until the
    // program ends, so they go in `init.arena`, freed in one go at exit.
    const arena = init.arena.allocator();
    const from_files: []const CoursePlan = if (std.Io.Dir.cwd().openDir(init.io, "courses", .{ .iterate = true })) |dir| blk: {
        var folder = dir;
        defer folder.close(init.io);
        const loaded = try loadCourses(arena, init.io, folder, err);
        try err.flush();
        break :blk loaded;
    } else |e| blk: {
        try err.print("note: no courses folder ({s}); racing the built-in courses\n", .{@errorName(e)});
        try err.flush();
        break :blk try builtInCourses(arena, err);
    };
    var plans: std.ArrayList(CoursePlan) = .empty;
    try plans.appendSlice(arena, if (from_files.len > 0) from_files else try builtInCourses(arena, err));
    try plans.append(arena, .{ .name = "Route Planner", .text = route_text });
    const all_courses = plans.items;

    // The season: courses unlock after others, and a topological sort of those rules gives the order.
    const course_names = try arena.alloc([]const u8, all_courses.len);
    for (course_names, all_courses) |*name, plan| name.* = plan.name;
    // Rules about courses that aren't here (a courses folder of your own) are dropped: the season is the list order.
    const unlocks = parseUnlocks(gpa, course_names, unlocks_text) catch |e| switch (e) {
        error.UnknownCourse => try gpa.alloc(Unlock, 0),
        else => return e,
    };
    defer gpa.free(unlocks);
    const season = (try seasonOrder(gpa, course_names.len, unlocks)) orelse return error.CircularUnlocks;
    defer gpa.free(season);
    try out.print("season:", .{});
    for (season, 0..) |course, i| try out.print("{s} {s}", .{ if (i > 0) " >" else "", course_names[course] });
    try out.print("\n", .{});

    // Which course first? A typo still finds the course it's closest to (by edit distance), with a note.
    var question: std.Io.Writer.Allocating = .init(arena);
    try question.writer.writeAll("Which course first? (");
    for (course_names, 0..) |name, i| try question.writer.print("{s}{s}", .{ if (i > 0) ", " else "", name });
    try question.writer.writeAll(") ");
    const course_answer = askLine(in, out, question.written()) catch |e| switch (e) {
        error.StreamTooLong => null,
        else => return e,
    };
    var first_course: usize = 0;
    if (course_answer) |typed| if (typed.len > 0) {
        if (try closestCourse(gpa, all_courses, typed)) |pick| {
            first_course = pick.index;
            if (pick.distance > 0) {
                try err.print("note: no course \"{s}\"; did you mean \"{s}\"? racing it\n", .{ typed, all_courses[pick.index].name });
            }
        } else {
            try err.print("note: no course like \"{s}\"; racing {s}\n", .{ typed, all_courses[0].name });
        }
        try err.flush();
    };

    // A seed for the season's randomness: built in (`zig build run -Dseed=42`), typed (to replay a season) or a fresh
    // one. Printed either way. `build_options.seed` is known while compiling: with no -Dseed, the `if` never asks.
    const seed: u64 = if (build_options.seed) |built_in| built_in else blk: {
        const seed_answer = askLine(in, out, "Seed? (Enter for a random one) ") catch |e| switch (e) {
            error.StreamTooLong => null,
            else => return e,
        };
        break :blk if (seed_answer) |typed| std.fmt.parseInt(u64, typed, 10) catch freshSeed(init.io) else freshSeed(init.io);
    };
    try out.print("seed {d}\n", .{seed});

    var race_no: usize = 0;
    while (true) : (race_no += 1) {
        const start_at = std.mem.indexOfScalar(usize, season, first_course).?; // the season, from the course picked
        const plan = all_courses[season[(start_at + race_no) % season.len]];
        try out.print("\nrace {d}: {s}\n", .{ race_no + 1, plan.name });
        for (bests.items) |b| if (std.mem.eql(u8, b.course, plan.name)) {
            try out.print("best on {s}: ", .{plan.name});
            try printTime(out, b.time_s);
            try out.print(" by {s}\n", .{b.rider});
        };
        if (try playRace(gpa, out, &standings, plan, you_index, live, seed +% race_no)) |finish| {
            defer gpa.free(finish.rider);
            if (db) |d| results.add(d, .{ .race = races_done + 1, .course = plan.name, .rider = finish.rider, .time_s = finish.time_s }) catch |e| {
                try err.print("note: the result wasn't saved ({s})\n", .{@errorName(e)});
                try err.flush();
            };
            // The course's leaderboard, from every season ever played here.
            if (db) |d| if (results.fastest(d, arena, plan.name, 3)) |top| {
                try out.print("fastest on {s}:\n", .{plan.name});
                for (top, 1..) |row, place| {
                    try out.print("  {d}. ", .{place});
                    try printTime(out, row.time_s);
                    try out.print("  {s}\n", .{row.rider});
                }
            } else |e| {
                try err.print("note: no leaderboard ({s})\n", .{@errorName(e)});
                try err.flush();
            };
            const record: best_times.Best = .{ .course = plan.name, .rider = try arena.dupe(u8, finish.rider), .time_s = finish.time_s };
            if (try best_times.offer(arena, &bests, record)) {
                try out.print("a new best on {s}!\n", .{plan.name});
                try best_times.saveBests(gpa, init.io, std.Io.Dir.cwd(), bests.items);
            }
        }
        try printStandings(gpa, out, &standings);
        races_done += 1;
        try saveStandings(gpa, init.io, &standings, races_done);
        const again = askLine(in, out, "Race again? (y/n) ") catch |e| switch (e) {
            error.StreamTooLong => null, // an answer that long isn't "y"
            else => return e,
        };
        if (!wantsMore(again)) break;
    }

    // ...and flush sends what's in the buffer to the screen.
    try out.flush();
}

/// The game's name, in one place: the screen and the test both use it.
fn title() []const u8 {
    return "Terminal Tour";
}

/// The race card: the game's title and what today's race is, in a box.
fn raceCard(w: *std.Io.Writer) !void {
    try w.print("+------------------------------+\n", .{});
    try w.print("| {s:<28} |\n", .{title()});
    try w.print("|                              |\n", .{});
    try w.print("| Course:   {s:<18} |\n", .{course_name});
    try w.print("| Distance: {d:>5.1} km{s:<10} |\n", .{ distance_km, "" });
    try w.print("| Field:    {d} riders{s:<10} |\n", .{ riders, "" });
    try w.print("+------------------------------+\n", .{});
}

/// The courses, raced in turn.
/// One live frame: the course, time and leader; the road, ruler and you (drawn into a view of rows 2 to 4); and
/// the feed's last moments under it.
fn drawLive(out: *std.Io.Writer, screen: *Screen, race: *const Race, feed: *const Feed, label: []const u8, you: usize, clock: RaceClock) !void {
    screen.clear();
    var header_buf: [50]u8 = undefined;
    var header: std.Io.Writer = .fixed(&header_buf);
    header.print("{s}  {s}  ", .{ race.course.name, label }) catch {};
    printTime(&header, race.clock_s) catch {};
    header.print("  {d}x{s}", .{ clock.speed, if (clock.paused) "  paused" else "" }) catch {};
    screen.write(0, 0, header.buffered());
    var hud_buf: [50]u8 = undefined;
    var hud: std.Io.Writer = .fixed(&hud_buf);
    writeHud(&hud, race, you) catch {}; // a line too long for the frame is cut
    screen.write(0, 1, hud.buffered());
    var road = screen.view(2, 3);
    drawFrame(&road, race.riders, race.course.distance_m, you);
    var lines = feed.lines.iterator();
    var y: usize = 6;
    while (lines.next()) |line| : (y += 1) screen.write(2, y, line.text());
    try terminal.writeFrame(out, screen, .{ .you = race.riders[you].name, .leader = race.riders[race.leader()].name });
    try out.flush();
}

/// Your line of the frame: your effort (five bars) and energy, your place and your gap to the leader.
fn writeHud(w: *std.Io.Writer, race: *const Race, you: usize) !void {
    const rider = race.riders[you];
    try w.writeAll("effort ");
    for (1..6) |level| try w.writeByte(if (level <= rider.effort) '#' else '.');
    const energy_bars: usize = @intFromFloat(rider.energy / 10);
    try w.writeAll("  energy ");
    for (0..10) |bar| try w.writeByte(if (bar < energy_bars) '=' else ' ');
    const place = std.mem.indexOfScalar(usize, race.order, you).? + 1;
    const gap_m = race.riders[race.leader()].position_m - rider.position_m;
    try w.print("|  P{d} {s}{d:.0} m", .{ place, if (place == 1) "+" else "-", gap_m });
}

/// A seed nobody chose: 8 random bytes from the system, read as a number.
fn freshSeed(io: std.Io) u64 {
    var bytes: [8]u8 = undefined;
    io.random(&bytes);
    return std.mem.readInt(u64, &bytes, .little);
}

/// The courses built into the game: the generated list of course files, each read like a file from the folder.
fn builtInCourses(arena: std.mem.Allocator, notes: *std.Io.Writer) ![]CoursePlan {
    var plans: std.ArrayList(CoursePlan) = .empty;
    for (builtin_courses.files) |file| {
        if (try courseFromFile(arena, file.name, file.text, notes)) |plan| try plans.append(arena, plan);
    }
    return plans.items;
}

/// A course found by name: which one, and how many edits away the name was (0: exactly).
const CoursePick = struct { index: usize, distance: usize };

/// The course in `list` whose name is closest to `typed`, if one is within 3 edits.
fn closestCourse(gpa: std.mem.Allocator, list: []const CoursePlan, typed: []const u8) !?CoursePick {
    if (typed.len == 0) return null;
    var best: ?CoursePick = null;
    for (list, 0..) |course, i| {
        const distance = try editDistance(gpa, typed, course.name);
        if (distance <= 3 and (best == null or distance < best.?.distance)) best = .{ .index = i, .distance = distance };
    }
    return best;
}

/// One race on `plan`'s course, printed to `out`, its winner added to `standings`.
fn playRace(gpa: std.mem.Allocator, out: *std.Io.Writer, standings: *Standings, plan: CoursePlan, you_index: usize, live: ?std.Io, seed: ?u64) !?Finish {
    // Everything this race allocates comes from an arena: no frees one by one, one `deinit` for the lot
    // when the race is over. What must outlive the race (the standings) uses `gpa` itself.
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    const race_gpa = arena.allocator();
    const course = try parseCourse(race_gpa, plan.name, plan.text);
    const field = try loadField(race_gpa, roster_text); // fresh riders, all at the start
    // The race is one value: the loop steps it and prints what it says happened.
    var race = try Race.fromField(course, field);
    // With a seed, the riders' form of the day; without one (the tests), everyone at their usual speed.
    // The generator lives as long as the race: `race.chance` points into it.
    var prng: std.Random.DefaultPrng = .init(seed orelse 0);
    if (seed != null) {
        race.applyForm(prng.random());
        race.chance = prng.random(); // and chance events, from the same seed
        for (race.riders, 0..) |*rider, i| rider.computer = i != you_index; // everyone else rides themselves
    }
    race.marks = try planMarks(race_gpa, course); // in the race's arena, gone with it
    try race.trackOrder(race_gpa);
    try race.trackSplits(race_gpa);
    try race.trackLeaders(race_gpa);
    const profile = try ClimbProfile.init(race_gpa, course);
    try out.print("{d:.1} km, {d:.0} m of climbing; terrain:", .{ course.distance_m / 1000, profile.between(0, course.distance_m) });
    var kinds = course.terrainKinds().iterator();
    while (kinds.next()) |kind| try out.print(" {s}", .{@tagName(kind)});
    try out.print("\n", .{});
    // A frame of three rows, 50 characters wide, in the race's arena.
    var screen: Screen = try .init(race_gpa, 50, 3);
    var events: [16]Event = undefined;
    // The feed remembers the race's last few moments: a ring buffer of `feed_size` lines, no allocation.
    var feed_lines: [feed_size]FeedLine = undefined;
    var feed: Feed = .init(&feed_lines);
    // ...and the whole commentary, as one growing text (in the race's arena).
    var log: std.Io.Writer.Allocating = .init(race_gpa);
    // Live: a taller frame (a header, the road, the feed), drawn over itself; the cursor hidden meanwhile.
    var live_screen: Screen = try .init(race_gpa, 50, 6 + feed_size);
    if (live != null) try out.writeAll(terminal.clear_screen ++ terminal.hide_cursor);
    defer if (live != null) out.writeAll(terminal.show_cursor) catch {}; // whatever happens, the cursor comes back
    // Keys as they're pressed, only while the race is live: the questions before it read whole lines.
    const stdin = std.Io.File.stdin();
    const raw: ?keyboard.RawMode = if (live != null) try keyboard.RawMode.enter(stdin) else null;
    defer if (raw) |r| r.leave(stdin); // on every way out of the race, the terminal goes back to normal
    var decoder: keyboard.KeyDecoder = .{};
    // Live, the race runs in real time: each frame draws the race, reads keys, sleeps, then runs however many race
    // steps the real time that passed is worth. Not live, it steps as fast as it can, one step per round.
    var clock: RaceClock = .{};
    var last_frame: std.Io.Timestamp = if (live) |io| .now(io, .awake) else undefined;
    var label_buf: [24]u8 = undefined;
    var label: []const u8 = "start";
    while (!race.done()) {
        var steps: u32 = 1;
        if (live) |io| {
            try drawLive(out, &live_screen, &race, &feed, label, you_index, clock);
            // Every key pressed since the last frame, in order (two presses of + are two speed-ups).
            var keys_buf: [16]keyboard.Key = undefined;
            for (try keyboard.readKeys(stdin, &decoder, &keys_buf)) |key| switch (key) {
                .char => |c| switch (c) {
                    'q' => {
                        try out.writeAll(terminal.show_cursor ++ "\nyou left the race\n");
                        return null; // no result: the race wasn't finished
                    },
                    ' ' => clock.paused = !clock.paused,
                    '+', '=' => clock.faster(),
                    '-' => clock.slower(),
                    else => {},
                },
                .up => race.riders[you_index].effort = @min(race.riders[you_index].effort + 1, 5),
                .down => race.riders[you_index].effort = @max(race.riders[you_index].effort - 1, 1),
                else => {},
            };
            try io.sleep(.fromMilliseconds(33), .awake); // about 30 frames a second
            const now: std.Io.Timestamp = .now(io, .awake);
            const real_ns: f64 = @floatFromInt(last_frame.durationTo(now).nanoseconds);
            last_frame = now;
            steps = clock.advance(real_ns / std.time.ns_per_s);
        }
        for (0..steps) |_| {
            if (race.done()) break;
            for (race.step(&events)) |event| switch (event) {
                .mark => |mark| {
                    label = mark.label(&label_buf);
                    feed.push(race.clock_s, "{s}: {s} leads", .{ label, race.riders[race.leader()].full_name });
                    try log.writer.print("{s}: {s} leads.\n", .{ label, race.riders[race.leader()].full_name });
                    if (live != null) continue; // live: the frame shows it all, so no lines of text
                    if (mark.kind != .km) { // the climb and the finale get a line of their own, no road
                        try out.print("  {s} at ", .{label});
                        try printTime(out, race.clock_s);
                        try out.print("\n", .{});
                        continue;
                    }
                    try out.print("{s} at ", .{label});
                    try printTime(out, race.clock_s);
                    try out.print(": leader is {c}", .{race.riders[race.leader()].name});
                    if (race.order.len >= 3) {
                        try out.print(", then {c}, {c}", .{ race.riders[race.order[1]].name, race.riders[race.order[2]].name });
                    }
                    try out.print("\n", .{});
                    drawFrame(&screen, race.riders, race.course.distance_m, you_index);
                    for (0..screen.height) |y| try out.print("  {s}\n", .{screen.row(y)});
                },
                .new_leader => |name| {
                    if (live == null) try out.print("  {c} takes the lead\n", .{name});
                    feed.push(race.clock_s, "{s} takes the lead", .{race.riderNamed(name).?.full_name});
                    try log.writer.print("{s} takes the lead.\n", .{race.riderNamed(name).?.full_name});
                },
                .puncture => |name| {
                    if (live == null) try out.print("  {c} punctures\n", .{name});
                    feed.push(race.clock_s, "{s} punctures", .{race.riderNamed(name).?.full_name});
                    try log.writer.print("{s} punctures.\n", .{race.riderNamed(name).?.full_name});
                },
                .finished => |name| {
                    feed.push(race.clock_s, "{s} crosses the line", .{race.riderNamed(name).?.full_name});
                    try log.writer.print("{s} crosses the line.\n", .{race.riderNamed(name).?.full_name});
                    if (live == null) {
                        try out.print("{c} crosses the line in ", .{name});
                        try printTime(out, race.clock_s);
                        try out.print("\n", .{});
                    }
                },
            };
        }
    }

    // The last moments, oldest first: everything older has been pushed out of the ring.
    try out.print("the finale:\n", .{});
    var lines = feed.lines.iterator();
    while (lines.next()) |line| {
        try out.print("  ", .{});
        try printTime(out, line.clock_s);
        try out.print("  {s}\n", .{line.text()});
    }
    try printResults(out, &race);
    try out.print("led the race:", .{});
    var leaders = race.led.iterator(.{}); // the set bits, lowest first: letter order
    while (leaders.next()) |i| try out.print(" {s}", .{race.riders[i].full_name});
    try out.print("\n", .{});
    // A summary sentence, then how often you were mentioned: counted with Horspool's search over the
    // whole commentary. The sentence is wrapped to 40 columns, a word at a time.
    if (race.order.len >= 3) {
        var summary: std.Io.Writer.Allocating = .init(race_gpa);
        const first = race.riders[race.order[0]];
        try summary.writer.print("{s} wins {s} in ", .{ first.full_name, course.name });
        try printTime(&summary.writer, race.clock_s);
        try summary.writer.print(", {d:.0} m ahead of {s}, with {s} third. ", .{
            race.course.distance_m - race.riders[race.order[1]].position_m, // the gap as the winner crossed the line
            race.riders[race.order[1]].full_name,
            race.riders[race.order[2]].full_name,
        });
        const you = race.riders[you_index].full_name;
        const mentions = Horspool.init(you).count(log.written());
        try summary.writer.print("{s}, your rider, was mentioned {d} times in the commentary.", .{ you, mentions });
        try wrap(out, summary.written(), 40);
    }

    // An optional has to be unwrapped before it's used. `orelse` gives a value to use when there's none...
    if (race.winner) |w| {
        try out.print("winner: {c} ({s})\n", .{ w, race.riderNamed(w).?.full_name });
        var pace_buf: [32]u8 = undefined;
        const pace = paceKmh(race.course.distance_m, race.clock_s);
        try out.print("average: {s}\n", .{try formatPace(&pace_buf, pace)});
    } else {
        try out.print("winner: ?\n", .{});
    }
    // ...and `if` with a capture runs only when there is one.
    // Named arguments: each hole says which value it wants, so the text reads like the sentence it prints.
    if (race.riderNamed(riderName(you_index))) |rider| {
        if (rider.finished(race.course.distance_m)) {
            try out.print("you ({[name]c}) crossed the line!\n", .{ .name = rider.name });
        } else {
            try out.print("you ({[name]c}) were {[gap]d:.0} m from the line\n", .{
                .name = rider.name,
                .gap = race.course.distance_m - rider.position_m,
            });
        }
    }
    if (race.winner) |w| try recordWin(gpa, standings, race.riderNamed(w).?.full_name);
    const w = race.winner orelse return null;
    return .{ .rider = try gpa.dupe(u8, race.riderNamed(w).?.full_name), .time_s = race.clock_s }; // the caller frees the name
}

/// Who won a race, and in what time.
const Finish = struct { rider: []const u8, time_s: u32 };

/// Wins per rider name. The map owns its keys: each is a copy, freed by `freeStandings`.
const Standings = std.StringHashMapUnmanaged(u32);

/// One more win for `name`.
fn recordWin(gpa: std.mem.Allocator, standings: *Standings, name: []const u8) !void {
    if (standings.getPtr(name)) |wins| {
        wins.* += 1; // a name we've seen: change its count where it is
        return;
    }
    const key = try gpa.dupe(u8, name); // a name we haven't: the map gets its own copy
    errdefer gpa.free(key);
    try standings.put(gpa, key, 1);
}

/// Frees every key the standings own, then the map itself.
fn freeStandings(gpa: std.mem.Allocator, standings: *Standings) void {
    var keys = standings.keyIterator();
    while (keys.next()) |key| gpa.free(key.*);
    standings.deinit(gpa);
}

/// One line of the standings table.
const Row = struct {
    name: []const u8,
    wins: u32,

    /// Sorting order: most wins first, then by name.
    fn before(_: void, a: Row, b: Row) bool {
        if (a.wins != b.wins) return a.wins > b.wins;
        return std.mem.lessThan(u8, a.name, b.name);
    }
};

/// Prints the standings, most wins first. A map has no order of its own, so the rows go into a list
/// that can be sorted.
fn printStandings(gpa: std.mem.Allocator, w: *std.Io.Writer, standings: *const Standings) !void {
    var rows: std.ArrayList(Row) = .empty;
    defer rows.deinit(gpa);
    var entries = standings.iterator();
    while (entries.next()) |entry| try rows.append(gpa, .{ .name = entry.key_ptr.*, .wins = entry.value_ptr.* });
    std.mem.sort(Row, rows.items, {}, Row.before);
    try w.print("standings:\n", .{});
    for (rows.items) |row| try w.print("  {d}  {s}\n", .{ row.wins, row.name });
}

/// The season so far, written to the save file.
fn saveStandings(gpa: std.mem.Allocator, io: std.Io, standings: *const Standings, races: u32) !void {
    var wins: std.ArrayList(save.Win) = .empty;
    defer wins.deinit(gpa);
    var entries = standings.iterator();
    while (entries.next()) |entry| try wins.append(gpa, .{ .name = entry.key_ptr.*, .wins = entry.value_ptr.* });
    try save.saveSeason(gpa, io, std.Io.Dir.cwd(), .{ .races = races, .wins = wins.items });
}

/// Does this answer mean "yes, race again"? Anything starting with y or Y does.
fn wantsMore(answer: ?[]const u8) bool {
    const text = answer orelse return false;
    return text.len > 0 and std.ascii.toLower(text[0]) == 'y';
}

test "the game has a title" {
    try std.testing.expectEqualStrings("Terminal Tour", title());
}

test "race card lists the course, distance and riders" {
    var buf: [512]u8 = undefined;
    var w: std.Io.Writer = .fixed(&buf);
    try raceCard(&w);
    const card = w.buffered();
    try std.testing.expect(std.mem.indexOf(u8, card, "Compile Pass") != null);
    try std.testing.expect(std.mem.indexOf(u8, card, "12.5 km") != null);
    try std.testing.expect(std.mem.indexOf(u8, card, "8 riders") != null);
}

test "two wins for the same name count two" {
    const gpa = std.testing.allocator;
    var standings: Standings = .empty;
    defer freeStandings(gpa, &standings);
    try recordWin(gpa, &standings, "Heap");
    try recordWin(gpa, &standings, "Heap");
    try std.testing.expectEqual(@as(?u32, 2), standings.get("Heap"));
}

test "a name with no wins isn't in the standings" {
    const gpa = std.testing.allocator;
    var standings: Standings = .empty;
    defer freeStandings(gpa, &standings);
    try recordWin(gpa, &standings, "Heap");
    try std.testing.expectEqual(@as(?u32, null), standings.get("Buffer"));
}

test "the standings keep their own copy of each name" {
    const gpa = std.testing.allocator;
    var standings: Standings = .empty;
    defer freeStandings(gpa, &standings);
    var line = "Heap".*; // a name in a buffer that gets reused, like a field freed after its race
    try recordWin(gpa, &standings, &line);
    line = "Junk".*;
    try std.testing.expectEqual(@as(?u32, 1), standings.get("Heap"));
}

test "the standings print most wins first" {
    const gpa = std.testing.allocator;
    var standings: Standings = .empty;
    defer freeStandings(gpa, &standings);
    try recordWin(gpa, &standings, "Buffer");
    try recordWin(gpa, &standings, "Heap");
    try recordWin(gpa, &standings, "Heap");
    var buf: [128]u8 = undefined;
    var w: std.Io.Writer = .fixed(&buf);
    try printStandings(gpa, &w, &standings);
    try std.testing.expectEqualStrings("standings:\n  2  Heap\n  1  Buffer\n", w.buffered());
}

test "yes means race again" {
    try std.testing.expect(wantsMore("y"));
    try std.testing.expect(wantsMore("Yes"));
    try std.testing.expect(!wantsMore("n"));
    try std.testing.expect(!wantsMore(""));
    try std.testing.expect(!wantsMore(null));
}

/// Two courses for the tests, as plain text (the built-in course files read the same).
const test_courses = [_]CoursePlan{
    .{ .name = course_name, .text = compile_pass_text },
    .{ .name = "Linker Loop", .text = linker_loop_text },
};

test "a whole race leaks nothing, and its winner is in the standings" {
    const gpa = std.testing.allocator; // fails the test if anything allocated isn't freed
    var standings: Standings = .empty;
    defer freeStandings(gpa, &standings);
    var buf: [8192]u8 = undefined;
    var out: std.Io.Writer = .fixed(&buf);
    for (test_courses) |plan| {
        if (try playRace(gpa, &out, &standings, plan, 7, null, null)) |finish| gpa.free(finish.rider);
    }
    try std.testing.expectEqual(@as(?u32, 1), standings.get("Heap"));
    try std.testing.expectEqual(@as(?u32, 1), standings.get("Buffer"));
}

test "a course name with a typo finds the course" {
    const gpa = std.testing.allocator;
    try std.testing.expectEqual(@as(?usize, 1), (try closestCourse(gpa, &test_courses, "linker lop")).?.index);
    try std.testing.expectEqual(@as(?usize, 0), (try closestCourse(gpa, &test_courses, "Compile Pas")).?.index);
    try std.testing.expectEqual(@as(usize, 0), (try closestCourse(gpa, &test_courses, "compile pass")).?.distance);
}

test "a course name too far from any course finds none" {
    const gpa = std.testing.allocator;
    try std.testing.expect(try closestCourse(gpa, &test_courses, "Gravel Grinder") == null);
    try std.testing.expect(try closestCourse(gpa, &test_courses, "") == null);
}

test "the HUD shows your effort, energy, place and gap" {
    var field: [8]Rider = undefined;
    var race = Race.init(&field, .{ .name = "Test", .distance_m = 1000 }, &.{ 10, 12 }, &.{});
    try race.trackOrder(std.testing.allocator);
    defer std.testing.allocator.free(race.order);
    race.riders[0].effort = 4;
    race.riders[0].energy = 64;
    var events: [16]Event = undefined;
    for (0..10) |_| _ = race.step(&events);
    var buf: [64]u8 = undefined;
    var w: std.Io.Writer = .fixed(&buf);
    try writeHud(&w, &race, 0);
    try std.testing.expectEqualStrings("effort ####.  energy =====     |  P2 -15 m", w.buffered()); // 64 less 10 s at effort 4: 59
}

test "the help is built into the game, and every built-in course reads" {
    try std.testing.expect(std.mem.indexOf(u8, help, "zig build run") != null);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var notes: std.Io.Writer.Discarding = .init(&.{});
    const plans = try builtInCourses(arena.allocator(), &notes.writer);
    try std.testing.expectEqual(@as(usize, 2), plans.len);
    try std.testing.expectEqualStrings("Compile Pass", plans[0].name);
}

test "the version is a real version number, from build.zig.zon" {
    const version = try std.SemanticVersion.parse(build_options.version);
    try std.testing.expect(version.major > 0 or version.minor > 0 or version.patch > 0);
}
