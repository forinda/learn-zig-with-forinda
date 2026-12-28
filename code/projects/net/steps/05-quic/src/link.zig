//! A link that loses things, on purpose and repeatably.
//!
//! A real network loses packets for reasons nobody controls: a queue filled up somewhere, a radio faded, a cable
//! was unplugged. That is impossible to test against, because the same program run twice gives two answers and
//! neither can be checked. So the loss here is decided by a seeded random and the delay is a number, which makes
//! every run identical — on this machine, on yours, and on all three of the operating systems CI builds on.
//!
//! What that costs is honesty about what is being measured. These are not packets crossing a wire. The sender's
//! behaviour over them is real; the link they cross is arithmetic.

const std = @import("std");

/// How the link behaves: how often it drops something, how long a one-way trip takes, and the seed that fixes
/// which packets are the unlucky ones.
pub const Options = struct {
    loss: f64,
    delay_ms: u64,
    seed: u64,
    /// Drop the nth packet offered to the link and no other. For tests that need one loss in a known place
    /// rather than a loss rate.
    drop_at: ?usize = null,
};

pub const Link = struct {
    loss: f64,
    delay_ms: u64,
    random: std.Random.DefaultPrng,
    drop_at: ?usize,
    sent: usize = 0,
    dropped: usize = 0,

    pub fn init(options: Options) Link {
        return .{
            .loss = options.loss,
            .delay_ms = options.delay_ms,
            .random = .init(options.seed),
            .drop_at = options.drop_at,
        };
    }

    /// Offers one packet to the link. True when it arrives, false when the link ate it.
    ///
    /// The sender is told nothing either way. That is the whole difficulty: from the sending end a lost packet
    /// and a slow one look the same, and the only way to tell them apart is to wait and see.
    pub fn send(l: *Link) bool {
        l.sent += 1;
        if (l.drop_at) |n| {
            if (l.sent - 1 == n) {
                l.dropped += 1;
                return false;
            }
            return true;
        }
        if (l.loss <= 0) return true;
        if (l.random.random().float(f64) < l.loss) {
            l.dropped += 1;
            return false;
        }
        return true;
    }
};

test "a lossless link delivers everything" {
    var l: Link = .init(.{ .loss = 0, .delay_ms = 1, .seed = 1 });
    for (0..1000) |_| try std.testing.expect(l.send());
    try std.testing.expectEqual(@as(usize, 0), l.dropped);
}

test "a link set to lose one in ten loses about one in ten" {
    var l: Link = .init(.{ .loss = 0.1, .delay_ms = 1, .seed = 1 });
    for (0..10_000) |_| _ = l.send();
    // Seeded, so this is a fixed number rather than a probability: wide enough not to be brittle, tight enough
    // that a link ignoring its loss rate fails.
    try std.testing.expect(l.dropped > 800 and l.dropped < 1200);
}

test "the same seed drops the same packets" {
    var a: Link = .init(.{ .loss = 0.3, .delay_ms = 1, .seed = 42 });
    var b: Link = .init(.{ .loss = 0.3, .delay_ms = 1, .seed = 42 });
    for (0..500) |_| try std.testing.expectEqual(b.send(), a.send());
}
