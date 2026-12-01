//! A million decisions, three ways: Tour's own Zig (choosePlan), the tree-walker, and the bytecode machine.
//! `zig build bench -Doptimize=ReleaseFast`

const std = @import("std");
const value = @import("value.zig");
const eval = @import("eval.zig");
const vm = @import("vm.zig");

const decisions = 1_000_000;

fn choosePlan(in: value.Inputs) value.Plan {
    if (in.energy < 20) return .recover;
    if (in.plan == .recover and in.energy < 60) return .recover;
    if (in.to_go < 1000) return .attack;
    if (in.terrain == .climb and in.keen and in.energy > 50) return .attack;
    return .steady;
}

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;
    const text = try std.Io.Dir.cwd().readFileAlloc(io, "riders/default.ride", init.arena.allocator(), .limited(1 << 20));
    const script, const code = try vm.build(init.arena.allocator(), text);
    // The inputs are made first, so the timings are the decisions alone.
    const inputs = try gpa.alloc(value.Inputs, decisions);
    defer gpa.free(inputs);
    var prng: std.Random.DefaultPrng = .init(1);
    const r = prng.random();
    for (inputs) |*in| in.* = .{ .energy = r.float(f64) * 100, .to_go = r.float(f64) * 12_500, .terrain = r.enumValue(value.Terrain), .keen = r.boolean(), .plan = r.enumValue(value.Plan) };

    // #region measure
    var counts: [3][3]u32 = @splat(@splat(0)); // per way, how many of each plan: used, so nothing is optimised away
    var times: [3]i96 = undefined;
    var e: eval.Evaluator = .{ .script = script, .gpa = gpa };
    defer e.deinit();
    for (0..3) |way| {
        const start = std.Io.Timestamp.now(io, .awake);
        for (inputs) |in| {
            const plan = switch (way) {
                0 => choosePlan(in),
                1 => try e.run(in),
                else => vm.run(code, in),
            };
            counts[way][@intFromEnum(plan)] += 1;
        }
        times[way] = start.untilNow(io, .awake).toNanoseconds();
    }
    // #endregion measure
    std.debug.print("same answers all three ways: {}\n", .{std.meta.eql(counts[0], counts[1]) and std.meta.eql(counts[0], counts[2])});
    for ([_][]const u8{ "Zig (choosePlan)", "tree-walker", "bytecode VM" }, times) |name, ns| {
        std.debug.print("{s:<17} {d:>6.1} ns a decision\n", .{ name, @as(f64, @floatFromInt(ns)) / decisions });
    }
}
