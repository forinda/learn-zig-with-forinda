//! The two inner loops of a matrix multiply, written so the machine can do several numbers at once.

const std = @import("std");

/// Both ways are kept so this step can measure them against each other. The project uses `wide`.
pub var way: enum { plain, wide } = .wide;

/// How many f64 fit in one register of this machine: 4 with AVX2, 2 with plain SSE, 8 with AVX-512.
pub const wide = std.simd.suggestVectorLength(f64) orelse 1;
const Wide = @Vector(wide, f64);

// #region axpy
/// out += v * in, number by number.
pub fn axpy(out: []f64, in: []const f64, v: f64) void {
    if (way == .plain) {
        for (out, in) |*sum, w| sum.* += v * w;
        return;
    }
    const all = out.len / wide * wide;
    const spread: Wide = @splat(v);
    var i: usize = 0;
    while (i < all) : (i += wide) {
        const have: Wide = out[i..][0..wide].*;
        const with: Wide = in[i..][0..wide].*;
        out[i..][0..wide].* = have + spread * with;
    }
    while (i < out.len) : (i += 1) out[i] += v * in[i];
}

// #endregion axpy

// #region inner
/// The sum of a times b, number by number.
pub fn inner(a: []const f64, b: []const f64) f64 {
    if (way == .plain) {
        var total: f64 = 0;
        for (a, b) |x, y| total += x * y;
        return total;
    }
    const all = a.len / wide * wide;
    var sums: Wide = @splat(0);
    var i: usize = 0;
    while (i < all) : (i += wide) {
        const x: Wide = a[i..][0..wide].*;
        const y: Wide = b[i..][0..wide].*;
        sums += x * y;
    }
    var sum = @reduce(.Add, sums);
    while (i < a.len) : (i += 1) sum += a[i] * b[i];
    return sum;
}
// #endregion inner
