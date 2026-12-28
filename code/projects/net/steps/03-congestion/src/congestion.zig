//! Why TCP behaves the way it does: a sender that starts slow, speeds up while nothing is lost, and backs off
//! sharply the moment something is.
//!
//! The link underneath is simulated, in `link.zig`. Nothing here opens a socket and nothing reads the clock: the
//! loss is decided by a seeded random and the time is advanced by the simulation, so the table this prints is the
//! same on every machine and in CI on three operating systems. What is measured is the algorithm's own behaviour
//! over a controlled link, not a journey across a real network.

const std = @import("std");
const link = @import("link.zig");

test "the window doubles each round trip while nothing is lost" {
    var sender: Sender = .init();
    try std.testing.expectEqual(@as(f64, 1), sender.window);
    // One ack per packet in flight: a window of 1 acked once becomes 2, then 2 acked twice becomes 4.
    for ([_]usize{ 1, 2, 4, 8 }) |in_flight| {
        for (0..in_flight) |_| sender.onAck();
        try std.testing.expectEqual(@as(f64, @floatFromInt(in_flight * 2)), sender.window);
    }
}

test "a loss halves the window and leaves slow start" {
    var sender: Sender = .init();
    sender.window = 16;
    sender.onLoss();
    try std.testing.expectEqual(@as(f64, 8), sender.threshold);
    try std.testing.expectEqual(@as(f64, 8), sender.window);
    // Past the threshold the growth is about one packet per round trip, not a doubling. "About", because each
    // ack adds 1/window and the window moves as it goes: eight acks from eight give 8.95, not 9.
    const before = sender.window;
    for (0..8) |_| sender.onAck();
    try std.testing.expectApproxEqAbs(before + 1, sender.window, 0.1);
    // The point is which of the two it is: slow start would have made this 16.
    try std.testing.expect(sender.window < before * 1.5);
}

test "a packet lost in the middle of a window is sent again, not covered by a later one" {
    // Window 4 after three acks; drop the second packet of that round and nothing else. The packets behind the
    // gap arrived, but the sender cannot know which went missing, so everything from the gap is sent again.
    var l: link.Link = .init(.{ .loss = 0, .delay_ms = 10, .seed = 1, .drop_at = 3 });
    const stats = run(&l, 8);
    try std.testing.expectEqual(@as(usize, 8), stats.delivered);
    try std.testing.expectEqual(@as(usize, 1), l.dropped);
    // The gap opens at the first packet of a window of four, so all four are sent again - not the one that was
    // lost. Counting how many arrived rather than which ones credits a later packet to the gap and resends one.
    try std.testing.expectEqual(@as(usize, 4), stats.retransmits);
}

test "every byte arrives over a link that drops one in ten" {
    var l: link.Link = .init(.{ .loss = 0.1, .delay_ms = 10, .seed = 7 });
    const stats = run(&l, 200);
    try std.testing.expectEqual(@as(usize, 200), stats.delivered);
    try std.testing.expect(stats.retransmits > 0);
}

test "a lossless link needs no retransmission" {
    var l: link.Link = .init(.{ .loss = 0, .delay_ms = 10, .seed = 7 });
    const stats = run(&l, 200);
    try std.testing.expectEqual(@as(usize, 200), stats.delivered);
    try std.testing.expectEqual(@as(usize, 0), stats.retransmits);
}

test "the same seed gives the same run" {
    var a: link.Link = .init(.{ .loss = 0.2, .delay_ms = 10, .seed = 7 });
    var b: link.Link = .init(.{ .loss = 0.2, .delay_ms = 10, .seed = 7 });
    try std.testing.expectEqual(run(&a, 200), run(&b, 200));
}

test "more loss costs more time" {
    var easy: link.Link = .init(.{ .loss = 0.0, .delay_ms = 10, .seed = 7 });
    var hard: link.Link = .init(.{ .loss = 0.2, .delay_ms = 10, .seed = 7 });
    try std.testing.expect(run(&hard, 200).ms > run(&easy, 200).ms);
}

// #region sender
/// What a run cost: how much arrived, how much had to be sent twice, and how long it took on the simulated clock.
pub const Stats = struct {
    delivered: usize,
    retransmits: usize,
    ms: u64,
};

/// A sender that does not know what the link can carry and has to find out.
///
/// There is no number it could be told. The capacity is shared with everyone else sending at the same time and
/// changes as they come and go, so the only way to learn it is to send more until something is lost, and the only
/// signal that it has gone too far is the loss itself.
pub const Sender = struct {
    /// How many packets may be in flight at once. A fraction, because past the threshold it grows by less than
    /// one packet per ack.
    window: f64,
    /// Where doubling stops and crawling begins: half of whatever the window was when loss last happened.
    threshold: f64,

    pub fn init() Sender {
        // One packet. Not a guess at the capacity - a deliberate refusal to guess.
        return .{ .window = 1, .threshold = std.math.inf(f64) };
    }

    /// A packet arrived. Below the threshold the window grows by one per ack, which doubles it every round trip;
    /// above it, by one per round trip, which is a straight line.
    pub fn onAck(sender: *Sender) void {
        if (sender.window < sender.threshold) {
            sender.window += 1;
        } else {
            sender.window += 1 / sender.window;
        }
    }

    /// A packet was lost. The window halves and the doubling stops there.
    ///
    /// Halving is not politeness. Every sender sharing the link does this, and a sender that did not would take
    /// capacity from the ones that did - which is why the rule has to be the same for everyone for any of it to
    /// work.
    pub fn onLoss(sender: *Sender) void {
        sender.threshold = @max(sender.window / 2, 1);
        sender.window = sender.threshold;
    }
};
// #endregion sender

// #region run
/// Sends `packets` over `l` until every one has arrived, and reports what it cost.
///
/// A packet with no ack by the retransmission timeout is sent again. There is nothing else to go on: a lost
/// packet and a slow one look identical from here, which is why the timeout has to be longer than the trip and
/// why a sender that sets it too short makes a slow link worse by filling it with copies.
pub fn run(l: *link.Link, packets: usize) Stats {
    var sender: Sender = .init();
    var stats: Stats = .{ .delivered = 0, .retransmits = 0, .ms = 0 };
    var next: usize = 0; // the next packet not yet sent for the first time
    var acked: usize = 0;
    const rto_ms: u64 = 100;

    while (acked < packets) {
        // Fill the window, then wait a round trip for the answers.
        const in_flight = @min(@as(usize, @intFromFloat(sender.window)), packets - acked);
        // How many arrived *in a row* from the start of the window, not how many arrived. A packet behind a gap
        // has arrived at the receiver and still cannot be acknowledged, because the sender is counting a stream
        // of bytes and the stream stops at the hole: crediting it to the gap would declare a packet delivered
        // that never came.
        var in_a_row: usize = 0;
        var gap = false;
        for (0..in_flight) |i| {
            const which = acked + i;
            if (which >= next) next = which + 1;
            const ok = l.send();
            if (!ok) gap = true;
            if (!gap) in_a_row += 1;
        }
        stats.ms += l.delay_ms * 2; // there and back

        if (in_a_row == in_flight) {
            for (0..in_a_row) |_| sender.onAck();
            acked += in_a_row;
        } else {
            // Everything from the first gap is sent again, which is more than was lost: a sender that cannot
            // tell which packet went missing has to repeat the lot.
            stats.retransmits += in_flight - in_a_row;
            acked += in_a_row;
            sender.onLoss();
            stats.ms += rto_ms;
        }
    }
    stats.delivered = acked;
    return stats;
}
// #endregion run
