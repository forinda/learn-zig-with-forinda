//! The tree-walking evaluator: runs a checked script by visiting its tree, statement by statement, expression by
//! expression. It has no errors to return: the checker has already refused everything that could go wrong.

const std = @import("std");
const ast = @import("ast.zig");
const value = @import("value.zig");
const Value = value.Value;
const Plan = value.Plan;

// #region evaluator
pub const Evaluator = struct {
    script: ast.Script,
    inputs: value.Inputs = .{},
    /// The script's own names and their values, for one run (kept between runs, emptied, to reuse the memory).
    locals: std.StringHashMapUnmanaged(Value) = .empty,
    gpa: std.mem.Allocator,

    pub fn deinit(e: *Evaluator) void {
        e.locals.deinit(e.gpa);
    }

    /// The plan the script gives for these inputs; falling off the end is `steady`.
    pub fn run(e: *Evaluator, inputs: value.Inputs) error{OutOfMemory}!Plan {
        e.inputs = inputs;
        e.locals.clearRetainingCapacity();
        return try e.block(e.script.body) orelse .steady;
    }
    // #endregion evaluator

    // #region block
    /// Runs statements; a plan if one of them returned.
    fn block(e: *Evaluator, body: []const ast.Stmt) error{OutOfMemory}!?Plan {
        for (body) |stmt| switch (stmt) {
            .assign => |a| try e.locals.put(e.gpa, a.name, e.expr(a.value)),
            .@"return" => |r| return e.expr(r.value).plan,
            .@"if" => |i| {
                const taken = if (e.expr(i.condition).boolean) i.then else i.@"else";
                if (try e.block(taken)) |plan| return plan;
            },
        };
        return null;
    }
    // #endregion block

    // #region expr
    fn expr(e: *Evaluator, index: ast.Index) Value {
        return switch (e.script.exprs[index].kind) {
            .number => |n| .{ .number = n },
            .boolean => |b| .{ .boolean = b },
            .name => |n| value.builtin(n, e.inputs) orelse e.locals.get(n).?, // .?: the checker made sure it's set
            .unary => |u| switch (u.op) {
                .not => .{ .boolean = !e.expr(u.operand).boolean },
                .neg => .{ .number = -e.expr(u.operand).number },
                else => unreachable,
            },
            .binary => |b| switch (b.op) {
                // `and` and `or` look at their right side only when they need to, as in Python
                .@"and" => .{ .boolean = e.expr(b.lhs).boolean and e.expr(b.rhs).boolean },
                .@"or" => .{ .boolean = e.expr(b.lhs).boolean or e.expr(b.rhs).boolean },
                .eq => .{ .boolean = equal(e.expr(b.lhs), e.expr(b.rhs)) },
                .ne => .{ .boolean = !equal(e.expr(b.lhs), e.expr(b.rhs)) },
                else => arithmetic(b.op, e.expr(b.lhs).number, e.expr(b.rhs).number),
            },
        };
    }
    // #endregion expr
};

fn equal(a: Value, b: Value) bool {
    return switch (a) {
        .number => |n| n == b.number,
        .boolean => |x| x == b.boolean,
        .terrain => |t| t == b.terrain,
        .plan => |p| p == b.plan,
    };
}

/// The number operators. Dividing by zero gives infinity (f64's rule), not an error: a script can't fail.
pub fn arithmetic(op: ast.Op, l: f64, r: f64) Value {
    return switch (op) {
        .add => .{ .number = l + r },
        .sub => .{ .number = l - r },
        .mul => .{ .number = l * r },
        .div => .{ .number = l / r },
        .lt => .{ .boolean = l < r },
        .le => .{ .boolean = l <= r },
        .gt => .{ .boolean = l > r },
        .ge => .{ .boolean = l >= r },
        else => unreachable,
    };
}

const default_script =
    \\if energy < 20:
    \\    return recover
    \\if plan == recover and energy < 60:
    \\    return recover
    \\if to_go < 1000:
    \\    return attack
    \\if terrain == climb and keen and energy > 50:
    \\    return attack
    \\return steady
    \\
;

/// Tour's choosePlan, copied here so the test can hold the script to it.
fn choosePlan(in: value.Inputs) Plan {
    if (in.energy < 20) return .recover;
    if (in.plan == .recover and in.energy < 60) return .recover;
    if (in.to_go < 1000) return .attack;
    if (in.terrain == .climb and in.keen and in.energy > 50) return .attack;
    return .steady;
}

// #region test-same
test "the game's tactics as a script give choosePlan's answer, for every combination of inputs" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var problem: []const u8 = "";
    var at: @import("lexer.zig").Position = .{};
    var e: Evaluator = .{ .script = try @import("check.zig").checkText(arena.allocator(), default_script, &problem, &at), .gpa = std.testing.allocator };
    defer e.deinit();
    var tried: usize = 0;
    for (0..101) |energy| for ([_]f64{ 0, 500, 999, 1000, 5000 }) |to_go| for (std.enums.values(value.Terrain)) |terrain| {
        for ([_]bool{ false, true }) |keen| for (std.enums.values(Plan)) |plan| {
            const in: value.Inputs = .{ .energy = @floatFromInt(energy), .to_go = to_go, .terrain = terrain, .keen = keen, .plan = plan };
            try std.testing.expectEqual(choosePlan(in), try e.run(in));
            tried += 1;
        };
    };
    try std.testing.expectEqual(@as(usize, 9090), tried);
}
// #endregion test-same

// #region fuzz
test "damaged scripts that pass the checker always run, for any inputs" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(3);
    const r = prng.random();
    var buffer: [default_script.len + 8]u8 = undefined;
    var passed: usize = 0;
    for (0..20_000) |_| {
        _ = arena.reset(.retain_capacity);
        const len = default_script.len;
        @memcpy(buffer[0..len], default_script);
        for (0..r.uintAtMost(u8, 2)) |_| { // swap two characters, or blank one out
            const i = r.uintLessThan(usize, len);
            const j = r.uintLessThan(usize, len);
            if (r.boolean()) std.mem.swap(u8, &buffer[i], &buffer[j]) else buffer[i] = ' ';
        }
        var problem: []const u8 = "";
        var at: @import("lexer.zig").Position = .{};
        const script = @import("check.zig").checkText(arena.allocator(), buffer[0..len], &problem, &at) catch continue;
        passed += 1;
        var e: Evaluator = .{ .script = script, .gpa = std.testing.allocator };
        defer e.deinit();
        for (0..20) |_| _ = try e.run(.{
            .energy = r.float(f64) * 100,
            .to_go = r.float(f64) * 20_000,
            .terrain = r.enumValue(value.Terrain),
            .keen = r.boolean(),
            .plan = r.enumValue(Plan),
        });
    }
    try std.testing.expect(passed > 1000); // enough scripts got through to mean something
}
// #endregion fuzz
