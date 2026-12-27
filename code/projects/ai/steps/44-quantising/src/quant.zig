//! Storing each weight as one of sixteen levels.
//!
//! A weight is an f64: eight bytes, of which the model uses rather few. Sixteen levels need four bits, so two
//! weights share a byte — but sixteen levels spread over every weight in the model would be far too coarse, since
//! one large weight would stretch the levels and leave the small ones all reading zero. So the weights are cut into
//! short blocks, and each block gets its own scale. Within a block the weights are a similar size, and sixteen
//! levels across that narrow range are much finer than sixteen across the whole model.
//!
//! What is stored, per block of `size` weights: one f32 scale, and `size` four-bit codes. At the default block of
//! 32 that is 4 + 16 = 20 bytes where the f64s took 256.

const std = @import("std");
const graphs = @import("graph.zig");

const Allocator = std.mem.Allocator;
const Grid = graphs.Grid;

/// How many weights share one scale. Smaller is finer and costs more scales.
pub const size = 32;

/// The levels a code runs over. Four bits hold sixteen values; as a signed number that is -8 to 7, and the scale is
/// set from the largest weight in the block so that weight lands on 7.
pub const levels = 16;
pub const most = 7.0;

/// Bytes per weight, counting the share of its block's scale. At the default block that is 0.625, against 8.
pub fn perWeight(block: usize) f64 {
    return 0.5 + @as(f64, @sizeOf(f32)) / @as(f64, @floatFromInt(block));
}

/// A block's scale: the largest size in it, divided by the largest level.
///
/// A block of nothing but zeros has no largest size, and dividing by it would give every code a NaN. Its scale is
/// left at zero, which decodes every weight in it back to zero — which is what they were.
pub fn scaleOf(values: []const f64) f32 {
    var big: f64 = 0;
    for (values) |v| big = @max(big, @abs(v));
    return if (big == 0) 0 else @floatCast(big / most);
}

/// The code for one weight: the nearest of the sixteen levels.
pub fn codeOf(v: f64, scale: f32) i8 {
    if (scale == 0) return 0;
    const at = @round(v / scale);
    return @intFromFloat(std.math.clamp(at, -8, most));
}

/// The weight a code stands for.
pub fn valueOf(code: i8, scale: f32) f64 {
    return @as(f64, @floatFromInt(code)) * scale;
}

/// Squash a grid's values in place: every weight becomes the nearest of its block's sixteen levels.
///
/// This is the measurement, not the storage. The weights stay f64 so the model runs unchanged — but they are now
/// only the values four bits can hold, so the loss afterwards is the loss the stored model would give.
pub fn squash(values: []f64, block: usize) void {
    var at: usize = 0;
    while (at < values.len) : (at += block) {
        const upto = @min(at + block, values.len);
        const part = values[at..upto];
        const scale = scaleOf(part);
        for (part) |*v| v.* = valueOf(codeOf(v.*, scale), scale);
    }
}

/// What a model's weights would take, stored four bits each, against what they take as f64.
pub const Size = struct {
    weights: usize,
    blocks: usize,
    packed_bytes: usize,
    full_bytes: usize,

    pub fn smaller(self: Size) f64 {
        return @as(f64, @floatFromInt(self.full_bytes)) / @as(f64, @floatFromInt(self.packed_bytes));
    }
};

pub fn sizeOf(params: []const Grid, block: usize) Size {
    var weights: usize = 0;
    var blocks: usize = 0;
    for (params) |grid| {
        weights += grid.values.len;
        blocks += (grid.values.len + block - 1) / block;
    }
    return .{
        .weights = weights,
        .blocks = blocks,
        // Two codes to a byte, and one f32 scale per block.
        .packed_bytes = (weights + 1) / 2 + blocks * @sizeOf(f32),
        .full_bytes = weights * @sizeOf(f64),
    };
}

/// Pack codes two to a byte, so the saving is real rather than described.
pub fn pack(arena: Allocator, codes: []const i8) ![]u8 {
    const bytes = try arena.alloc(u8, (codes.len + 1) / 2);
    @memset(bytes, 0);
    for (codes, 0..) |code, i| {
        // A code is -8..7; stored as the four bits of code + 8, which is 0..15.
        const nibble: u8 = @intCast(@as(i16, code) + 8);
        if (i % 2 == 0) bytes[i / 2] |= nibble else bytes[i / 2] |= nibble << 4;
    }
    return bytes;
}

pub fn unpack(arena: Allocator, bytes: []const u8, count: usize) ![]i8 {
    const codes = try arena.alloc(i8, count);
    for (codes, 0..) |*code, i| {
        const nibble: u8 = if (i % 2 == 0) bytes[i / 2] & 0x0f else bytes[i / 2] >> 4;
        code.* = @intCast(@as(i16, nibble) - 8);
    }
    return codes;
}

test "a weight comes back within half a level" {
    var values = [_]f64{ 0.5, -0.25, 0.03, -0.9, 0.0, 0.44, -0.12, 0.7 };
    const before = values;
    const scale = scaleOf(&values);
    squash(&values, values.len);
    // Rounding to the nearest level can move a weight by at most half the gap between levels, which is the scale.
    for (before, values) |was, now| try std.testing.expect(@abs(was - now) <= scale / 2 + 1e-12);
}

test "the largest weight in a block lands on the top level" {
    var values = [_]f64{ 0.1, -0.8, 0.3 };
    squash(&values, values.len);
    // -0.8 sets the scale, so it lands on level -7 with no rounding of its own. What is left is the scale being
    // kept as an f32: seven significant digits, not the f64's sixteen. That error is the price of a 4-byte scale,
    // and asserting -0.8 exactly would be asserting something the design does not promise.
    try std.testing.expectApproxEqRel(-0.8, values[1], 1e-6);
    try std.testing.expect(values[1] != -0.8);
}

test "a block of zeros does not divide by zero" {
    var values = [_]f64{ 0, 0, 0, 0 };
    squash(&values, values.len);
    for (values) |v| try std.testing.expectEqual(@as(f64, 0), v);
}

test "codes survive being packed two to a byte" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const codes = [_]i8{ -8, 7, 0, -1, 3, -5, 6, 2, -3 };
    const bytes = try pack(arena.allocator(), &codes);
    // Nine codes, so five bytes: four full and one holding a single code.
    try std.testing.expectEqual(@as(usize, 5), bytes.len);
    const back = try unpack(arena.allocator(), bytes, codes.len);
    try std.testing.expectEqualSlices(i8, &codes, back);
}

test "a smaller block costs more scales and stores more bytes" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const grid = try Grid.init(arena.allocator(), 64, 64);
    const fine = sizeOf(&.{grid}, 16);
    const coarse = sizeOf(&.{grid}, 128);
    try std.testing.expect(fine.packed_bytes > coarse.packed_bytes);
    try std.testing.expect(coarse.smaller() > fine.smaller());
    // Both are far smaller than f64, which is the point.
    try std.testing.expect(fine.smaller() > 8);
}

test "the stored size matches what the arithmetic claims" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const grid = try Grid.init(arena.allocator(), 10, 10);
    const got = sizeOf(&.{grid}, 32);
    // 100 weights: 50 bytes of codes, and 4 blocks (32, 32, 32, 4) of one f32 scale each.
    try std.testing.expectEqual(@as(usize, 4), got.blocks);
    try std.testing.expectEqual(@as(usize, 50 + 16), got.packed_bytes);
    try std.testing.expectEqual(@as(usize, 800), got.full_bytes);
}
