//! Which numbers make what you've seen most probable? For a coin, for a bell curve, and for a line.

const std = @import("std");

// #region coin
/// The logarithm of how probable exactly these throws are, if heads has the chance `p`.
pub fn coin(heads: f64, tails: f64, p: f64) f64 {
    return heads * @log(p) + tails * @log(1 - p);
}

/// The chance that makes the throws most probable: simply the share of heads.
pub fn bestCoin(heads: f64, tails: f64) f64 {
    return heads / (heads + tails);
}
// #endregion coin

// #region bell
pub const Bell = struct {
    mean: f64,
    deviation: f64,

    /// The logarithm of the density at x.
    pub fn log(bell: Bell, x: f64) f64 {
        const away = (x - bell.mean) / bell.deviation;
        return -away * away / 2 - @log(bell.deviation * @sqrt(2.0 * std.math.pi));
    }

    /// The logarithm of how probable all these numbers are together.
    pub fn all(bell: Bell, numbers: []const f64) f64 {
        var sum: f64 = 0;
        for (numbers) |x| sum += bell.log(x);
        return sum;
    }

    /// The bell that makes them most probable: the mean, and the root of the average squared distance.
    pub fn best(numbers: []const f64) Bell {
        const count: f64 = @floatFromInt(numbers.len);
        var mean: f64 = 0;
        for (numbers) |x| mean += x / count;
        var variance: f64 = 0;
        for (numbers) |x| variance += (x - mean) * (x - mean) / count;
        return .{ .mean = mean, .deviation = @sqrt(variance) };
    }

    /// One step uphill, along the slopes of `all` for the mean and the deviation.
    pub fn uphill(bell: Bell, numbers: []const f64, rate: f64) Bell {
        const s = bell.deviation;
        var mean_slope: f64 = 0;
        var deviation_slope: f64 = 0;
        for (numbers) |x| {
            mean_slope += (x - bell.mean) / (s * s);
            deviation_slope += (x - bell.mean) * (x - bell.mean) / (s * s * s) - 1 / s;
        }
        const count: f64 = @floatFromInt(numbers.len);
        return .{ .mean = bell.mean + rate * mean_slope / count, .deviation = s + rate * deviation_slope / count };
    }
};
// #endregion bell

// #region line
pub const Line = struct {
    w: f64,
    b: f64,

    /// How far each point lies above or below the line, squared, and all added up.
    pub fn squares(line: Line, points: []const [2]f64) f64 {
        var sum: f64 = 0;
        for (points) |p| {
            const away = p[1] - (line.w * p[0] + line.b);
            sum += away * away;
        }
        return sum;
    }

    /// The logarithm of how probable the points are, if each one lies around the line by a bell curve.
    pub fn log(line: Line, points: []const [2]f64, deviation: f64) f64 {
        var sum: f64 = 0;
        for (points) |p| {
            const around: Bell = .{ .mean = line.w * p[0] + line.b, .deviation = deviation };
            sum += around.log(p[1]);
        }
        return sum;
    }
};
// #endregion line

// #region data
/// Twelve mornings in March, in degrees.
pub const mornings = [_]f64{ -0.5, 1.2, 0.3, 2.1, 1.0, -1.1, 1.6, 0.8, 2.9, 0.1, 1.4, 0.6 };

/// Eight rides: hundreds of metres uphill, and how many hours they took.
pub const rides = [_][2]f64{ .{ 0, 1.3 }, .{ 1, 1.2 }, .{ 2, 2.6 }, .{ 3, 2.5 }, .{ 4, 3.9 }, .{ 5, 3.6 }, .{ 6, 4.4 }, .{ 7, 5.5 } };
// #endregion data

// #region test
test "no other chance fits the coin better" {
    for ([_][2]f64{ .{ 7, 3 }, .{ 1, 9 }, .{ 50, 50 } }) |seen| {
        const best = bestCoin(seen[0], seen[1]);
        for (1..100) |percent| {
            const p = @as(f64, @floatFromInt(percent)) / 100;
            try std.testing.expect(coin(seen[0], seen[1], p) <= coin(seen[0], seen[1], best));
        }
    }
}

test "no bell nearby fits better" {
    const best: Bell = .best(&mornings);
    for ([_]f64{ -0.1, 0, 0.1 }) |mean| for ([_]f64{ -0.1, 0, 0.1 }) |deviation| {
        const other: Bell = .{ .mean = best.mean + mean, .deviation = best.deviation + deviation };
        try std.testing.expect(other.all(&mornings) <= best.all(&mornings));
    };
}

test "walking uphill finds the same bell as the formula" {
    const best: Bell = .best(&mornings);
    var bell: Bell = .{ .mean = -3, .deviation = 3 };
    for (0..200) |_| bell = bell.uphill(&mornings, 0.3);
    try std.testing.expectApproxEqAbs(best.mean, bell.mean, 1e-9);
    try std.testing.expectApproxEqAbs(best.deviation, bell.deviation, 1e-9);
}

test "less squared error is more probable, whatever the deviation" {
    const start: Line = .{ .w = 0, .b = 0 };
    for ([_]f64{ 0.5, 1, 3 }) |s| for ([_]Line{ .{ .w = 0.6, .b = 1 }, .{ .w = 1, .b = -1 }, .{ .w = 0.2, .b = 3 } }) |line| {
        const less = start.squares(&rides) - line.squares(&rides);
        try std.testing.expectApproxEqAbs(less / (2 * s * s), line.log(&rides, s) - start.log(&rides, s), 1e-9);
    };
}
// #endregion test
