//! From scores to probabilities, and from a probability to how wrong it was.

const std = @import("std");

// #region softmax
/// Turns scores into probabilities, in place: all above 0, adding up to 1, the biggest score still the biggest.
pub fn softmax(values: []f32) void {
    const top = std.mem.max(f32, values); // subtracted first: e^100 doesn't fit in an f32
    var total: f32 = 0;
    for (values) |*v| {
        v.* = @exp(v.* - top);
        total += v.*;
    }
    for (values) |*v| v.* /= total;
}
// #endregion softmax

// #region loss
/// How wrong the probabilities were, given which answer was right: 0 when it was certain of it, larger the less it
/// believed it (cross-entropy).
pub fn loss(probabilities: []const f32, right: usize) f32 {
    return -@log(@max(probabilities[right], 1e-30)); // log(0) would be -inf
}
// #endregion loss

// #region test
test "softmax by hand" {
    var p = [_]f32{ 2, 1, -1 };
    softmax(&p);
    for (p, [_]f32{ 0.705, 0.259, 0.035 }) |got, want| try std.testing.expectApproxEqAbs(want, got, 0.001);
}

test "only the differences between scores count" {
    var small = [_]f32{ 0, 1 };
    var large = [_]f32{ 1000, 1001 };
    softmax(&small);
    softmax(&large);
    try std.testing.expectEqualSlices(f32, &small, &large);
}

test "a guess among n answers loses ln(n)" {
    var p: [6]f32 = @splat(0);
    softmax(&p);
    try std.testing.expectApproxEqAbs(@log(6.0), loss(&p, 3), 0.0001);
}
// #endregion test
