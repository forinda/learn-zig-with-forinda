//! What evidence does to a belief: Bayes' rule, and a filter for mails that counts words.

const std = @import("std");
const Mail = @import("mail.zig").Mail;

// #region rule
/// How likely it is after the evidence. `hit` is how often the evidence turns up if it's true, and `false_alarm` how often if it
/// isn't.
pub fn after(before: f64, hit: f64, false_alarm: f64) f64 {
    const right = before * hit;
    const wrong = (1 - before) * false_alarm;
    return right / (right + wrong);
}
// #endregion rule

// #region filter
/// Counts words in mails, and then says how likely a new mail is spam.
pub const Filter = struct {
    const Entry = struct { word: []const u8, seen: [2]f64 = .{ 0, 0 } };

    entries: [512]Entry = undefined,
    known: usize = 0,
    words: [2]f64 = .{ 0, 0 }, // how many in all, in real mails and in spam
    mails: [2]f64 = .{ 0, 0 },

    /// The mail's words have to stay where they are: the filter only points at them.
    pub fn learn(filter: *Filter, mail: Mail) void {
        const side: usize = @intFromBool(mail.spam);
        filter.mails[side] += 1;
        var words = std.mem.tokenizeScalar(u8, mail.text, ' ');
        while (words.next()) |word| {
            const entry = filter.find(word) orelse new: {
                filter.entries[filter.known] = .{ .word = word };
                filter.known += 1;
                break :new &filter.entries[filter.known - 1];
            };
            entry.seen[side] += 1;
            filter.words[side] += 1;
        }
    }

    fn find(filter: *Filter, word: []const u8) ?*Entry {
        for (filter.entries[0..filter.known]) |*entry| if (std.mem.eql(u8, entry.word, word)) return entry;
        return null;
    }

    /// How much a word speaks for spam: above 0 for it, below 0 against it. A word never seen says nothing.
    pub fn weight(filter: *Filter, word: []const u8) f64 {
        const entry = filter.find(word) orelse return 0;
        return @log(filter.share(entry, 1) / filter.share(entry, 0));
    }

    /// How large a word's share is among all words of one side. Each word counts once more than it was seen, so that no
    /// share is 0.
    fn share(filter: *Filter, entry: *const Entry, side: usize) f64 {
        return (entry.seen[side] + 1) / (filter.words[side] + @as(f64, @floatFromInt(filter.known)));
    }

    /// How likely a mail is spam: what you believed before, and then each word's weight.
    pub fn chance(filter: *Filter, text: []const u8) f64 {
        var sum = @log(filter.mails[1] / filter.mails[0]);
        var words = std.mem.tokenizeScalar(u8, text, ' ');
        while (words.next()) |word| sum += filter.weight(word);
        return fromLogOdds(sum);
    }
};

/// From the logarithm of "how many times as likely as not" back to a probability.
pub fn fromLogOdds(sum: f64) f64 {
    return 1 / (1 + @exp(-sum));
}
// #endregion filter

// #region test
const mails = @import("mail.zig").mails;

test "9 of 10 doped riders are caught, and yet most alarms are false" {
    try std.testing.expectApproxEqAbs(0.0090 / 0.0585, after(0.01, 0.9, 0.05), 1e-12);
    // Evidence that turns up equally often in both cases says nothing.
    try std.testing.expectApproxEqAbs(0.3, after(0.3, 0.7, 0.7), 1e-12);
}

test "the rule agrees with counting riders" {
    var prng: std.Random.DefaultPrng = .init(1);
    const random = prng.random();
    var alarms: f64 = 0;
    var doped: f64 = 0;
    for (0..1_000_000) |_| {
        const dopes = random.float(f64) < 0.01;
        if (random.float(f64) >= @as(f64, if (dopes) 0.9 else 0.05)) continue;
        alarms += 1;
        if (dopes) doped += 1;
    }
    try std.testing.expectApproxEqAbs(after(0.01, 0.9, 0.05), doped / alarms, 0.01);
}

test "adding logarithms is the rule, used again and again" {
    var belief: f64 = 0.01;
    var sum: f64 = @log(0.01 / 0.99);
    for (0..5) |_| {
        belief = after(belief, 0.9, 0.05);
        sum += @log(0.9 / 0.05);
        try std.testing.expectApproxEqAbs(belief, fromLogOdds(sum), 1e-12);
    }
}

test "a word seen only in spam, and one seen only in real mails" {
    var filter: Filter = .{};
    filter.learn(.{ .text = "free money", .spam = true });
    filter.learn(.{ .text = "ride tonight", .spam = false });
    try std.testing.expectApproxEqAbs(0.5, filter.chance("money tonight"), 1e-12);
    try std.testing.expect(filter.chance("free money") > 0.5);
    try std.testing.expectApproxEqAbs(0.5, filter.chance("words nobody knows"), 1e-12);
}

test "on mails it has never seen, it beats always saying 'real'" {
    var filter: Filter = .{};
    for (mails, 0..) |mail, i| if (i % 3 != 2) filter.learn(mail);
    var right: usize = 0;
    var always_real: usize = 0;
    for (mails, 0..) |mail, i| if (i % 3 == 2) {
        if ((filter.chance(mail.text) > 0.5) == mail.spam) right += 1;
        if (!mail.spam) always_real += 1;
    };
    try std.testing.expectEqual(12, always_real);
    try std.testing.expect(right > 16);
}
// #endregion test
