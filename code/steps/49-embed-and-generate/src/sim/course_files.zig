//! Courses from files: every `.txt` in a folder is a course, named after its file.

const std = @import("std");

const CoursePlan = @import("course.zig").CoursePlan;
const course_format = @import("course_format.zig");

/// Every `.txt` file in `dir` as a course, in name order. Names and texts are allocated from `arena` and live as long
/// as it does. `dir` must have been opened with `.iterate = true`. A file that can't be read as a course is skipped,
/// with a note on `notes` saying where the problem is.
pub fn loadCourses(arena: std.mem.Allocator, io: std.Io, dir: std.Io.Dir, notes: *std.Io.Writer) ![]CoursePlan {
    var found: std.ArrayList(CoursePlan) = .empty;
    var entries = dir.iterate();
    while (try entries.next(io)) |entry| {
        if (entry.kind != .file or !std.mem.endsWith(u8, entry.name, ".txt")) continue;
        const text = try dir.readFileAlloc(io, entry.name, arena, .limited(64 * 1024)); // a course is small
        if (try courseFromFile(arena, entry.name, text, notes)) |plan| try found.append(arena, plan);
    }
    // A folder lists its files in whatever order the system keeps them: sort, so the order is the same everywhere.
    std.mem.sort(CoursePlan, found.items, {}, byName);
    return found.items;
}

// #region from-file
/// A course file's text as a course: named by the file unless it names itself. `null`, with a note saying where the
/// problem is, if it can't be read. The same for a file in a folder and a course built into the program.
pub fn courseFromFile(arena: std.mem.Allocator, file_name: []const u8, text: []const u8, notes: *std.Io.Writer) !?CoursePlan {
    var problem: course_format.Problem = undefined;
    const file = course_format.readCourseFile(arena, text, &problem) catch |e| {
        try notes.print("note: courses/{s}:{d}:{d}: {s} \"{s}\"", .{ file_name, problem.at.line, problem.at.column, @errorName(e), problem.found });
        if (problem.suggestion) |s| try notes.print(" (did you mean \"{s}\"?)", .{s});
        try notes.writeAll("; skipped\n");
        return null;
    };
    return .{ .name = file.name orelse try courseName(arena, file_name), .text = file.text };
}
// #endregion from-file

fn byName(_: void, a: CoursePlan, b: CoursePlan) bool {
    return std.mem.lessThan(u8, a.name, b.name);
}

/// "route-planner.txt" becomes "Route Planner": no extension, dashes as spaces, each word capitalised.
pub fn courseName(arena: std.mem.Allocator, file_name: []const u8) ![]u8 {
    const stem = std.fs.path.stem(file_name); // "route-planner.txt" without its extension
    const name = try arena.dupe(u8, stem);
    for (name, 0..) |*c, i| {
        if (c.* == '-') c.* = ' ';
        if (i == 0 or name[i - 1] == ' ') c.* = std.ascii.toUpper(c.*);
    }
    return name;
}

test "every .txt in the folder is a course, named by its file, in name order" {
    const io = std.testing.io;
    var tmp = std.testing.tmpDir(.{ .iterate = true });
    defer tmp.cleanup();
    try tmp.dir.writeFile(io, .{ .sub_path = "linker-loop.txt", .data = "flat 5000\n" });
    try tmp.dir.writeFile(io, .{ .sub_path = "compile-pass.txt", .data = "flat 4000\n" });
    try tmp.dir.writeFile(io, .{ .sub_path = "notes.md", .data = "not a course" });
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var notes: std.Io.Writer.Discarding = .init(&.{});
    const loaded = try loadCourses(arena.allocator(), io, tmp.dir, &notes.writer);
    try std.testing.expectEqual(@as(usize, 2), loaded.len);
    try std.testing.expectEqualStrings("Compile Pass", loaded[0].name);
    try std.testing.expectEqualStrings("flat 4000\n", loaded[0].text);
    try std.testing.expectEqualStrings("Linker Loop", loaded[1].name);
}

test "a file name becomes a course name" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    try std.testing.expectEqualStrings("Route Planner", try courseName(arena.allocator(), "route-planner.txt"));
    try std.testing.expectEqualStrings("Heap Hill", try courseName(arena.allocator(), "heap-hill.txt"));
}

test "an empty folder has no courses" {
    var tmp = std.testing.tmpDir(.{ .iterate = true });
    defer tmp.cleanup();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var notes: std.Io.Writer.Discarding = .init(&.{});
    try std.testing.expectEqual(@as(usize, 0), (try loadCourses(arena.allocator(), std.testing.io, tmp.dir, &notes.writer)).len);
}

test "a course file can name itself, and a broken one is skipped with a note saying where" {
    const io = std.testing.io;
    var tmp = std.testing.tmpDir(.{ .iterate = true });
    defer tmp.cleanup();
    try tmp.dir.writeFile(io, .{ .sub_path = "hill.txt", .data = "name \"Heap Hill\"\nclimb 3 km 8%\n" });
    try tmp.dir.writeFile(io, .{ .sub_path = "typo.txt", .data = "flat 1 km\nclmb 2 km 6%\n" });
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var buf: [128]u8 = undefined;
    var notes: std.Io.Writer = .fixed(&buf);
    const loaded = try loadCourses(arena.allocator(), io, tmp.dir, &notes);
    try std.testing.expectEqual(@as(usize, 1), loaded.len);
    try std.testing.expectEqualStrings("Heap Hill", loaded[0].name);
    try std.testing.expectEqualStrings("climb 3000 8\n", loaded[0].text);
    try std.testing.expectEqualStrings("note: courses/typo.txt:2:1: UnknownTerrain \"clmb\" (did you mean \"climb\"?); skipped\n", notes.buffered());
}

test "a course file's text is a course, with or without a folder" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var notes: std.Io.Writer.Discarding = .init(&.{});
    const plan = (try courseFromFile(arena.allocator(), "heap-hill.txt", "climb 3 km 8%\n", &notes.writer)).?;
    try std.testing.expectEqualStrings("Heap Hill", plan.name);
    try std.testing.expectEqualStrings("climb 3000 8\n", plan.text);
    try std.testing.expect(try courseFromFile(arena.allocator(), "bad.txt", "clmb 1\n", &notes.writer) == null);
}
