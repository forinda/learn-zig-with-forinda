//! Line diffs: the fewest lines to delete and insert to turn one text into another (Myers' algorithm, git's default),
//! printed as a unified diff with three lines of context around each change, as `git diff` prints it.

const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;

pub const Edit = enum { same, delete, insert };

/// A text's lines, without their line ends. `ends_with_newline` says whether the last line had one.
pub const Lines = struct {
    lines: []const []const u8,
    ends_with_newline: bool,

    pub fn split(gpa: Allocator, text: []const u8) !Lines {
        var list: std.ArrayList([]const u8) = .empty;
        var it = std.mem.splitScalar(u8, text, '\n');
        while (it.next()) |line| try list.append(gpa, line);
        const ends = text.len > 0 and text[text.len - 1] == '\n';
        if (ends or text.len == 0) _ = list.pop(); // the empty piece after the last newline isn't a line
        return .{ .lines = try list.toOwnedSlice(gpa), .ends_with_newline = ends or text.len == 0 };
    }
};

// #region myers
/// The edits turning `a` into `b`, as few as possible. Myers: for d = 0, 1, 2... edits, find how far along each
/// diagonal k (k = x - y) a path with d edits can reach, taking free diagonal moves (equal lines) as far as they go.
/// The first d that reaches the end is the shortest; walking back through the saved rounds gives the edits.
pub fn myers(gpa: Allocator, a: []const []const u8, b: []const []const u8) ![]Edit {
    const n: isize = @intCast(a.len);
    const m: isize = @intCast(b.len);
    const max: usize = a.len + b.len;
    const offset: isize = @intCast(max + 1);
    var v = try gpa.alloc(isize, 2 * max + 3); // v[k + offset]: the furthest x reached on diagonal k
    defer gpa.free(v);
    @memset(v, 0);
    var trace: std.ArrayList([]isize) = .empty; // v as it was before each round, to walk back through
    defer {
        for (trace.items) |t| gpa.free(t);
        trace.deinit(gpa);
    }
    var d: isize = 0;
    outer: while (d <= max) : (d += 1) {
        try trace.append(gpa, try gpa.dupe(isize, v));
        var k: isize = -d;
        while (k <= d) : (k += 2) {
            const down = k == -d or (k != d and v[@intCast(k - 1 + offset)] < v[@intCast(k + 1 + offset)]);
            var x: isize = if (down) v[@intCast(k + 1 + offset)] else v[@intCast(k - 1 + offset)] + 1;
            var y = x - k;
            while (x < n and y < m and std.mem.eql(u8, a[@intCast(x)], b[@intCast(y)])) : ({
                x += 1;
                y += 1;
            }) {}
            v[@intCast(k + offset)] = x;
            if (x >= n and y >= m) break :outer;
        }
    }
    return backtrack(gpa, trace.items, n, m, offset);
}
// #endregion myers

/// From the end back to the start, one round at a time: which neighbour diagonal each step came from says whether it
/// was a delete or an insert; the diagonal run before it is equal lines.
fn backtrack(gpa: Allocator, trace: []const []isize, n: isize, m: isize, offset: isize) ![]Edit {
    var edits: std.ArrayList(Edit) = .empty;
    var x = n;
    var y = m;
    var d: isize = @intCast(trace.len - 1);
    while (d >= 0) : (d -= 1) {
        const v = trace[@intCast(d)];
        const k = x - y;
        const down = k == -d or (k != d and v[@intCast(k - 1 + offset)] < v[@intCast(k + 1 + offset)]);
        const prev_k = if (down) k + 1 else k - 1;
        const prev_x = v[@intCast(prev_k + offset)];
        const prev_y = prev_x - prev_k;
        while (x > prev_x and y > prev_y) {
            try edits.append(gpa, .same);
            x -= 1;
            y -= 1;
        }
        if (d > 0) try edits.append(gpa, if (down) .insert else .delete);
        x = prev_x;
        y = prev_y;
    }
    std.mem.reverse(Edit, edits.items);
    return edits.toOwnedSlice(gpa);
}

// #region hunks
/// The edits as hunks: runs of changes with up to three equal lines on each side, as `git diff` prints them.
pub fn writeUnified(w: *Io.Writer, gpa: Allocator, a: Lines, b: Lines) !void {
    const edits = try myers(gpa, a.lines, b.lines);
    defer gpa.free(edits);
    const context = 3;
    var i: usize = 0;
    while (i < edits.len) {
        if (edits[i] == .same) {
            i += 1;
            continue;
        }
        // A hunk starts up to 3 lines before this change, and ends when 7 equal lines in a row (3 + 3 + 1) separate
        // it from the next change, or at the end.
        const start = i -| context;
        var end = i;
        var same_run: usize = 0;
        while (end < edits.len) : (end += 1) {
            same_run = if (edits[end] == .same) same_run + 1 else 0;
            if (same_run > 2 * context) {
                same_run -= 1; // the 7th equal line isn't in the hunk: `end` points at it
                break;
            }
        }
        end -= same_run -| context; // keep 3 trailing lines of context
        try writeHunk(w, a, b, edits, start, end);
        i = end;
    }
}
// #endregion hunks

fn writeHunk(w: *Io.Writer, a: Lines, b: Lines, edits: []const Edit, start: usize, end: usize) !void {
    var ai: usize = 0; // where `start` is in a and b
    var bi: usize = 0;
    for (edits[0..start]) |e| {
        if (e != .insert) ai += 1;
        if (e != .delete) bi += 1;
    }
    var a_count: usize = 0;
    var b_count: usize = 0;
    for (edits[start..end]) |e| {
        if (e != .insert) a_count += 1;
        if (e != .delete) b_count += 1;
    }
    try w.writeAll("@@ -");
    try writeRange(w, ai, a_count);
    try w.writeAll(" +");
    try writeRange(w, bi, b_count);
    try w.writeAll(" @@");
    if (functionLine(a.lines[0..ai])) |line| try w.print(" {s}", .{line});
    try w.writeAll("\n");
    var x = ai;
    var y = bi;
    for (edits[start..end]) |e| switch (e) {
        .same => {
            try writeLine(w, ' ', a, x);
            x += 1;
            y += 1;
        },
        .delete => {
            try writeLine(w, '-', a, x);
            x += 1;
        },
        .insert => {
            try writeLine(w, '+', b, y);
            y += 1;
        },
    };
}

/// "1,6" for six lines from line 1; "1" alone for one line; "0,0" for none (git's form for an empty side).
fn writeRange(w: *Io.Writer, start: usize, count: usize) !void {
    if (count == 1) return w.print("{d}", .{start + 1});
    try w.print("{d},{d}", .{ if (count == 0) start else start + 1, count });
}

fn writeLine(w: *Io.Writer, mark: u8, text: Lines, index: usize) !void {
    try w.print("{c}{s}\n", .{ mark, text.lines[index] });
    if (index == text.lines.len - 1 and !text.ends_with_newline) try w.writeAll("\\ No newline at end of file\n");
}

// #region funcname
/// git shows, after a hunk's header, the nearest line above it that looks like the start of a function: by default,
/// any line starting with a letter, `_` or `$`. A guess, made for C, and right surprisingly often.
fn functionLine(above: []const []const u8) ?[]const u8 {
    var i = above.len;
    while (i > 0) {
        i -= 1;
        const line = above[i];
        if (line.len > 0 and (std.ascii.isAlphabetic(line[0]) or line[0] == '_' or line[0] == '$')) return line[0..@min(line.len, 80)];
    }
    return null;
}
// #endregion funcname

test "the shortest edits, and what they are" {
    const gpa = std.testing.allocator;
    const a = [_][]const u8{ "keep", "drop me", "keep too" };
    const b = [_][]const u8{ "keep", "keep too", "new last" };
    const edits = try myers(gpa, &a, &b);
    defer gpa.free(edits);
    try std.testing.expectEqualSlices(Edit, &.{ .same, .delete, .same, .insert }, edits);
}

test "unified output, hunk headers and the no-newline mark, as git prints them" {
    const gpa = std.testing.allocator;
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    var out: Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    try writeUnified(&out.writer, gpa, try .split(arena.allocator(), "keep\ndrop me\nkeep too\n"), try .split(arena.allocator(), "keep\nkeep too\nnew last"));
    try std.testing.expectEqualStrings(
        \\@@ -1,3 +1,3 @@
        \\ keep
        \\-drop me
        \\ keep too
        \\+new last
        \\\ No newline at end of file
        \\
    , out.written());
}
