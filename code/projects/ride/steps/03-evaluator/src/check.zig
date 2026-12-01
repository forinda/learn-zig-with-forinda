//! The checker: reads a script's tree before it ever runs, and refuses anything running couldn't do. A name nobody
//! gave a value, a number compared with a terrain, an `if` on a number, a plan that isn't one. A script that passes
//! can't fail while it runs, so the race never has to deal with a script error mid-race.

const std = @import("std");
const ast = @import("ast.zig");
const value = @import("value.zig");
const Position = @import("lexer.zig").Position;
const Type = value.Type;
const Allocator = std.mem.Allocator;

/// The local names known at a point in the script, and their types.
const Locals = std.StringHashMapUnmanaged(Type);

pub const Checker = struct {
    arena: Allocator,
    script: ast.Script,
    problem: []const u8 = "",
    problem_at: Position = .{},

    pub fn check(c: *Checker) error{ Check, OutOfMemory }!void {
        var locals: Locals = .empty;
        try c.block(c.script.body, &locals);
    }

    // #region block
    /// Checks a block, leaving in `locals` the names certainly given a value by the end of it, on every path.
    fn block(c: *Checker, body: []const ast.Stmt, locals: *Locals) !void {
        for (body) |stmt| switch (stmt) {
            .assign => |a| {
                if (value.builtin(a.name, .{}) != null) return c.fail(a.at, "{s} comes from the race, and can't be assigned", .{a.name});
                const t = try c.expr(a.value, locals);
                if (locals.get(a.name)) |was| if (was != t) {
                    return c.fail(a.at, "{s} was {s}, and can't become {s}", .{ a.name, value.typeName(was), value.typeName(t) });
                };
                try locals.put(c.arena, a.name, t);
            },
            .@"return" => |r| {
                const t = try c.expr(r.value, locals);
                if (t != .plan) return c.fail(r.at, "return needs a plan (steady, attack or recover), not {s}", .{value.typeName(t)});
            },
            .@"if" => |i| {
                const t = try c.expr(i.condition, locals);
                if (t != .boolean) return c.fail(c.script.exprs[i.condition].at, "an if needs True or False, not {s}", .{value.typeName(t)});
                var then = try locals.clone(c.arena);
                try c.block(i.then, &then);
                var otherwise = try locals.clone(c.arena);
                try c.block(i.@"else", &otherwise);
                // After the if: names given a value on both sides. A side that always returns doesn't count: the
                // script never gets past the if that way.
                locals.* = if (returns(i.then)) otherwise else if (returns(i.@"else")) then else try both(c.arena, then, otherwise);
            },
        };
    }
    // #endregion block

    // #region expr
    /// The type an expression always has, or an error saying why it can't have one.
    fn expr(c: *Checker, index: ast.Index, locals: *const Locals) !Type {
        const e = c.script.exprs[index];
        switch (e.kind) {
            .number => return .number,
            .boolean => return .boolean,
            .name => |n| {
                if (value.builtin(n, .{})) |v| return v;
                if (locals.get(n)) |t| return t;
                return c.fail(e.at, "{s} has no value here{s}", .{ n, try c.suggest(n, locals) });
            },
            .unary => |u| {
                const t = try c.expr(u.operand, locals);
                const want: Type = if (u.op == .not) .boolean else .number;
                if (t != want) return c.fail(e.at, "{s} needs {s}, not {s}", .{ ast.symbol(u.op), value.typeName(want), value.typeName(t) });
                return t;
            },
            .binary => |b| {
                const l = try c.expr(b.lhs, locals);
                const r = try c.expr(b.rhs, locals);
                const want: ?Type = switch (b.op) {
                    .add, .sub, .mul, .div, .lt, .le, .gt, .ge => .number,
                    .@"and", .@"or" => .boolean,
                    .eq, .ne => null, // any type, the same on both sides
                    .not, .neg => unreachable,
                };
                if (want) |w| if (l != w or r != w) {
                    return c.fail(e.at, "{s} needs {s} on both sides, not {s} and {s}", .{ ast.symbol(b.op), value.typeName(w), value.typeName(l), value.typeName(r) });
                };
                if (l != r) return c.fail(e.at, "{s} compares {s} with {s}: they're never equal", .{ ast.symbol(b.op), value.typeName(l), value.typeName(r) });
                return switch (b.op) {
                    .add, .sub, .mul, .div => .number,
                    else => .boolean,
                };
            },
        }
    }
    // #endregion expr

    /// ", did you mean energy?" when a known name is one or two letters away (edit distance, as in Part 5).
    fn suggest(c: *Checker, name: []const u8, locals: *const Locals) ![]const u8 {
        const known = [_][]const u8{ "energy", "to_go", "terrain", "keen", "plan", "flat", "climb", "descent", "steady", "attack", "recover" };
        var best: ?[]const u8 = null;
        var best_distance: usize = 3;
        var names = locals.keyIterator();
        for (known) |k| try consider(name, k, &best, &best_distance);
        while (names.next()) |k| try consider(name, k.*, &best, &best_distance);
        return if (best) |b| std.fmt.allocPrint(c.arena, ", did you mean {s}?", .{b}) else "";
    }

    fn fail(c: *Checker, at: Position, comptime fmt: []const u8, args: anytype) error{ Check, OutOfMemory } {
        c.problem = try std.fmt.allocPrint(c.arena, fmt, args);
        c.problem_at = at;
        return error.Check;
    }
};

fn consider(name: []const u8, candidate: []const u8, best: *?[]const u8, best_distance: *usize) !void {
    const d = editDistance(name, candidate);
    if (d < best_distance.*) {
        best.* = candidate;
        best_distance.* = d;
    }
}

/// How many one-letter changes turn `a` into `b` (Levenshtein), for names of at most 32 letters.
fn editDistance(a: []const u8, b: []const u8) usize {
    if (a.len > 32 or b.len > 32) return 99;
    var row: [33]usize = undefined;
    for (&row, 0..) |*cell, j| cell.* = j;
    for (a, 1..) |ca, i| {
        var diagonal = row[0];
        row[0] = i;
        for (b, 1..) |cb, j| {
            const above = row[j];
            row[j] = @min(@min(row[j] + 1, row[j - 1] + 1), diagonal + @intFromBool(ca != cb));
            diagonal = above;
        }
    }
    return row[b.len];
}

/// Whether running `body` always reaches a return.
fn returns(body: []const ast.Stmt) bool {
    if (body.len == 0) return false;
    return switch (body[body.len - 1]) {
        .@"return" => true,
        .@"if" => |i| returns(i.then) and returns(i.@"else"),
        .assign => false,
    };
}

/// The names in both maps (with the same type: the checker has already refused a change of type).
fn both(arena: Allocator, a: Locals, b: Locals) !Locals {
    var out: Locals = .empty;
    var it = a.iterator();
    while (it.next()) |e| if (b.contains(e.key_ptr.*)) try out.put(arena, e.key_ptr.*, e.value_ptr.*);
    return out;
}

/// Parses and checks `text`; the problem and where, if there is one.
pub fn checkText(arena: Allocator, text: []const u8, problem: *[]const u8, at: *Position) !ast.Script {
    const script = try @import("parser.zig").parse(arena, text, problem, at);
    var c: Checker = .{ .arena = arena, .script = script };
    c.check() catch |err| {
        problem.* = c.problem;
        at.* = c.problem_at;
        return err;
    };
    return script;
}

test "the checker's errors, in plain words, and where" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const cases = [_]struct { []const u8, []const u8, u32, u32 }{
        .{ "if energy:\n    return attack\n", "an if needs True or False, not a number", 1, 4 },
        .{ "if terrain == 3:\n    return attack\n", "== compares a terrain with a number: they're never equal", 1, 12 },
        .{ "return energy\n", "return needs a plan (steady, attack or recover), not a number", 1, 1 },
        .{ "energy = 5\n", "energy comes from the race, and can't be assigned", 1, 1 },
        .{ "if enrgy < 20:\n    return recover\n", "enrgy has no value here, did you mean energy?", 1, 4 },
        .{ "x = 1\nx = keen\n", "x was a number, and can't become True or False", 2, 1 },
        .{ "if keen:\n    t = 5\nreturn steady if t\n", "expected the end of the line, found if", 3, 15 },
        .{ "if keen:\n    t = 5\nif t > 3:\n    return attack\n", "t has no value here", 3, 4 },
        .{ "x = keen and 3\n", "and needs True or False on both sides, not True or False and a number", 1, 10 },
    };
    for (cases) |c| {
        var problem: []const u8 = "";
        var at: Position = .{};
        _ = checkText(arena.allocator(), c[0], &problem, &at) catch {};
        try std.testing.expectEqualStrings(c[1], problem);
        try std.testing.expectEqual(Position{ .line = c[2], .column = c[3] }, at);
    }
}

test "a name given a value on every path is fine after the if; a returning branch doesn't count" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var problem: []const u8 = "";
    var at: Position = .{};
    _ = try checkText(arena.allocator(),
        \\if keen:
        \\    push = 60
        \\else:
        \\    push = 80
        \\if energy < 10:
        \\    return recover
        \\else:
        \\    late = to_go < 1000
        \\if late and energy > push:
        \\    return attack
        \\return steady
        \\
    , &problem, &at);
}
