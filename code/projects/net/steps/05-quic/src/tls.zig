//! TLS 1.3: agreeing on a key nobody watching can work out, then talking under it.
//!
//! The cryptography here is all `std.crypto`'s. What this file adds is the part a specification describes and a
//! library cannot do for you: which secret is derived from which, in what order, and what a record looks like.
//!
//! This is for understanding. It must never terminate real traffic — see the page for why.

const std = @import("std");
const Allocator = std.mem.Allocator;

const Sha256 = std.crypto.hash.sha2.Sha256;
const Hkdf = std.crypto.kdf.hkdf.HkdfSha256;
const Aead = std.crypto.aead.aes_gcm.Aes128Gcm;

/// The transcript hash of some bytes: what the handshake messages so far add up to.
fn sha(text: []const u8) [Sha256.digest_length]u8 {
    var out: [Sha256.digest_length]u8 = undefined;
    Sha256.hash(text, &out, .{});
    return out;
}

test "the schedule derives the keys RFC 8446 says it should, stage by stage" {
    // The point of this test is that it recomputes the chain instead of calling schedule's own helper: early
    // secret, the "derived" step, the handshake secret, then the two traffic secrets and their keys. Dropping a
    // stage from schedule - the "derived" expansion is the easy one to lose - changes these bytes.
    const shared: [32]u8 = @splat(0x2a);
    const transcript = sha("client hello | server hello");

    const zeros: [32]u8 = @splat(0);
    const early = Hkdf.extract(&.{0}, &zeros);
    const derived = std.crypto.tls.hkdfExpandLabel(Hkdf, early, "derived", &sha(""), 32);
    const handshake = Hkdf.extract(&derived, &shared);
    const c_secret = std.crypto.tls.hkdfExpandLabel(Hkdf, handshake, "c hs traffic", &transcript, 32);
    const s_secret = std.crypto.tls.hkdfExpandLabel(Hkdf, handshake, "s hs traffic", &transcript, 32);
    const want_ck = std.crypto.tls.hkdfExpandLabel(Hkdf, c_secret, "key", "", Aead.key_length);
    const want_sk = std.crypto.tls.hkdfExpandLabel(Hkdf, s_secret, "key", "", Aead.key_length);
    const want_civ = std.crypto.tls.hkdfExpandLabel(Hkdf, c_secret, "iv", "", Aead.nonce_length);

    const keys = schedule(shared, transcript);
    try std.testing.expectEqualSlices(u8, &want_ck, &keys.client_key);
    try std.testing.expectEqualSlices(u8, &want_sk, &keys.server_key);
    try std.testing.expectEqualSlices(u8, &want_civ, &keys.client_iv);
}

test "a sealed record carries its inner content type, as a TLS 1.3 record must" {
    const gpa = std.testing.allocator;
    const keys = schedule(@splat(3), sha("t"));
    const sealed = try seal(gpa, keys, .client, 0, "hello");
    defer gpa.free(sealed);
    // RFC 8446 5.2: what is encrypted is the content followed by its real content type. Five bytes of content
    // are six bytes of plaintext, so the record is header + 6 + tag, not header + 5 + tag.
    try std.testing.expectEqual(std.crypto.tls.record_header_len + 6 + 16, sealed.len);
    const opened = try open(gpa, keys, .client, 0, sealed);
    defer gpa.free(opened);
    try std.testing.expectEqualStrings("hello", opened); // and the marker is removed again, not handed back
}

test "a plaintext too large for a record is refused rather than truncated" {
    const gpa = std.testing.allocator;
    const keys = schedule(@splat(3), sha("t"));
    const huge = try gpa.alloc(u8, 65_520);
    defer gpa.free(huge);
    @memset(huge, 'x');
    // The length field is two bytes. Casting into it without checking turns a large write into a panic.
    try std.testing.expectError(error.PlaintextTooLong, seal(gpa, keys, .client, 0, huge));
}

test "the key schedule agrees with the one std uses to talk to real servers" {
    // `std.crypto.tls.hkdfExpandLabel` is what `std.crypto.tls.Client` derives its keys with, so agreeing with it
    // is agreeing with an implementation that completes handshakes against real servers.
    const secret: [32]u8 = @splat(0x0b);
    const hash = sha("a transcript");
    const mine = expandLabel(secret, "c hs traffic", &hash, 32);
    const theirs = std.crypto.tls.hkdfExpandLabel(Hkdf, secret, "c hs traffic", &hash, 32);
    try std.testing.expectEqualSlices(u8, &theirs, &mine);
}

test "both sides of an exchange derive the same keys" {
    const client = std.crypto.dh.X25519.KeyPair.generateDeterministic(@splat(1));
    const server = std.crypto.dh.X25519.KeyPair.generateDeterministic(@splat(2));
    const shared_c = try std.crypto.dh.X25519.scalarmult(client.secret_key, server.public_key);
    const shared_s = try std.crypto.dh.X25519.scalarmult(server.secret_key, client.public_key);
    try std.testing.expectEqualSlices(u8, &shared_s, &shared_c);
    const transcript = sha("client hello | server hello");
    const a = schedule(shared_c, transcript);
    const b = schedule(shared_s, transcript);
    try std.testing.expectEqualSlices(u8, &b.client_key, &a.client_key);
    try std.testing.expectEqualSlices(u8, &b.server_key, &a.server_key);
    // The two directions must not share a key: one key for both would let a record be replayed back.
    try std.testing.expect(!std.mem.eql(u8, &a.client_key, &a.server_key));
}

test "a different transcript gives different keys" {
    const shared: [32]u8 = @splat(7);
    const a = schedule(shared, sha("one hello"));
    const b = schedule(shared, sha("another hello"));
    try std.testing.expect(!std.mem.eql(u8, &a.client_key, &b.client_key));
}

test "a sealed record opens to what went in" {
    const gpa = std.testing.allocator;
    const keys = schedule(@splat(3), sha("hello"));
    const message = "the quick brown fox jumps over the lazy dog, ten times over, at some length";
    const sealed = try seal(gpa, keys, .client, 0, message);
    defer gpa.free(sealed);
    const opened = try open(gpa, keys, .client, 0, sealed);
    defer gpa.free(opened);
    try std.testing.expectEqualStrings(message, opened);
}

test "a record claiming more bytes than arrived is refused" {
    // Five bytes of header saying 300 bytes follow, and ten that did.
    var short: [15]u8 = @splat(0);
    short[0..5].* = .{ 0x17, 0x03, 0x03, 0x01, 0x2c };
    try std.testing.expectError(error.Incomplete, readRecord(&short));
}

test "a record longer than the maximum is refused" {
    var header: [5]u8 = .{ 0x17, 0x03, 0x03, 0, 0 };
    std.mem.writeInt(u16, header[3..5], std.crypto.tls.max_ciphertext_len + 1, .big);
    try std.testing.expectError(error.RecordTooBig, readRecord(&header));
}

test "a record sealed by one side does not open as the other's" {
    // The schedule derives a key per direction precisely so this cannot work. A record layer that reaches for
    // one of them whatever direction it is handed throws that away and never touches the other key at all.
    const gpa = std.testing.allocator;
    const keys = schedule(@splat(3), sha("hello"));
    const sealed = try seal(gpa, keys, .client, 0, "attack at dawn");
    defer gpa.free(sealed);
    try std.testing.expectError(error.AuthenticationFailed, open(gpa, keys, .server, 0, sealed));
    // and it does open as what it is
    const opened = try open(gpa, keys, .client, 0, sealed);
    defer gpa.free(opened);
    try std.testing.expectEqualStrings("attack at dawn", opened);
}

test "a sealed record opened with the wrong sequence fails" {
    const gpa = std.testing.allocator;
    const keys = schedule(@splat(3), sha("hello"));
    const sealed = try seal(gpa, keys, .client, 0, "attack at dawn");
    defer gpa.free(sealed);
    try std.testing.expectError(error.AuthenticationFailed, open(gpa, keys, .client, 1, sealed));
}

// #region schedule
/// Which end of the connection a record came from. A record travels under the key of the side that sent it, so
/// this is not bookkeeping: pick the wrong one and the tag does not match, which is the point.
pub const Side = enum { client, server };

/// The four things a connection needs once the handshake is done: a key and a starting nonce each way.
pub const Keys = struct {
    client_key: [Aead.key_length]u8,
    server_key: [Aead.key_length]u8,
    client_iv: [Aead.nonce_length]u8,
    server_iv: [Aead.nonce_length]u8,

    /// The key and starting nonce for one direction.
    pub fn of(keys: Keys, side: Side) struct { [Aead.key_length]u8, [Aead.nonce_length]u8 } {
        return switch (side) {
            .client => .{ keys.client_key, keys.client_iv },
            .server => .{ keys.server_key, keys.server_iv },
        };
    }
};

/// HKDF-Expand-Label from RFC 8446: HKDF, with the label and the transcript hash fed in as a structure rather
/// than as loose bytes, so a key derived for one purpose can never collide with a key derived for another.
fn expandLabel(secret: [32]u8, comptime label: []const u8, context: []const u8, comptime len: usize) [len]u8 {
    return std.crypto.tls.hkdfExpandLabel(Hkdf, secret, label, context, len);
}

/// The key schedule: the shared secret and the transcript become one secret per direction, and each of those
/// becomes a key and an iv.
///
/// The order is the specification's and is not arbitrary. The transcript goes in, so two handshakes that differ
/// anywhere - a single byte of either hello - end with different keys, and a recording of one is useless against
/// the other.
/// The handshake traffic keys, from the shared secret and the transcript so far.
///
/// These protect the rest of the handshake. The keys that protect an application's own bytes are a second pair,
/// derived from the master secret and the transcript through the server's Finished (RFC 8446 7.1), which this
/// step stops short of. main.zig sends a request under these keys to show the record layer working; a real peer
/// would use the application keys and reject these.
pub fn schedule(shared: [32]u8, transcript: [Sha256.digest_length]u8) Keys {
    const zeros: [32]u8 = @splat(0);
    const early = Hkdf.extract(&.{0}, &zeros);
    const derived = expandLabel(early, "derived", &emptyHash(), 32);
    const handshake = Hkdf.extract(&derived, &shared);
    const client_secret = expandLabel(handshake, "c hs traffic", &transcript, 32);
    const server_secret = expandLabel(handshake, "s hs traffic", &transcript, 32);
    return .{
        .client_key = expandLabel(client_secret, "key", "", Aead.key_length),
        .server_key = expandLabel(server_secret, "key", "", Aead.key_length),
        .client_iv = expandLabel(client_secret, "iv", "", Aead.nonce_length),
        .server_iv = expandLabel(server_secret, "iv", "", Aead.nonce_length),
    };
}

fn emptyHash() [Sha256.digest_length]u8 {
    return sha("");
}
// #endregion schedule

// #region records
/// A record as it arrives: what it claims to be, and the bytes after the five-byte header.
pub const Record = struct {
    kind: std.crypto.tls.ContentType,
    body: []const u8,
};

/// Reads one record's header and hands back the body it promised.
///
/// The length is two bytes the sender chose, so both ends of it are checked: that it is not longer than TLS
/// allows, and that the bytes it claims actually arrived. The maximum exists because this length is
/// attacker-controlled and a receiver that believes it will allocate whatever it is told to.
pub fn readRecord(bytes: []const u8) !Record {
    if (bytes.len < std.crypto.tls.record_header_len) return error.Incomplete;
    const length = std.mem.readInt(u16, bytes[3..5], .big);
    if (length > std.crypto.tls.max_ciphertext_len) return error.RecordTooBig;
    if (bytes.len < std.crypto.tls.record_header_len + length) return error.Incomplete;
    return .{
        .kind = @enumFromInt(bytes[0]),
        .body = bytes[std.crypto.tls.record_header_len..][0..length],
    };
}

/// The nonce for one record: the starting iv with the record's number mixed into its tail.
///
/// The number is never sent. Both ends count records instead, which is what makes a replayed record fail: it
/// arrives at a sequence that has moved on, and the tag no longer matches.
fn nonce(iv: [Aead.nonce_length]u8, seq: u64) [Aead.nonce_length]u8 {
    var out = iv;
    var counter: [8]u8 = undefined;
    std.mem.writeInt(u64, &counter, seq, .big);
    for (0..8) |i| out[out.len - 8 + i] ^= counter[i];
    return out;
}

/// Encrypts `plain` as one record: the header, the ciphertext, and the tag that proves neither was changed.
pub fn seal(gpa: Allocator, keys: Keys, side: Side, seq: u64, plain: []const u8) ![]u8 {
    const key, const iv = keys.of(side);
    // RFC 8446 5.2: the encrypted part is TLSInnerPlaintext - the content, then a byte saying what the content
    // really is. The visible header always claims application_data, so the true type is hidden with the rest.
    const inner_len = plain.len + 1;
    const body_len = inner_len + Aead.tag_length;
    // The length field is two bytes, and a record may not exceed 2^14 + 256 anyway. Casting without checking
    // turns a large write into a panic a caller cannot catch.
    if (body_len > std.math.maxInt(u16) or inner_len > (1 << 14)) return error.PlaintextTooLong;
    const out = try gpa.alloc(u8, std.crypto.tls.record_header_len + body_len);
    errdefer gpa.free(out);
    out[0] = @intFromEnum(std.crypto.tls.ContentType.application_data);
    out[1] = 0x03;
    out[2] = 0x03;
    std.mem.writeInt(u16, out[3..5], @intCast(body_len), .big);
    const inner = try gpa.alloc(u8, inner_len);
    defer gpa.free(inner);
    @memcpy(inner[0..plain.len], plain);
    inner[plain.len] = @intFromEnum(std.crypto.tls.ContentType.application_data);
    const body = out[std.crypto.tls.record_header_len..];
    var tag: [Aead.tag_length]u8 = undefined;
    // The header is authenticated but not encrypted: changing the length in flight breaks the tag.
    Aead.encrypt(body[0..inner_len], &tag, inner, out[0..std.crypto.tls.record_header_len], nonce(iv, seq), key);
    @memcpy(body[inner_len..], &tag);
    return out;
}

/// Decrypts one record, or fails. There is no third outcome: a record whose tag does not match is not partly
/// readable, and returning what it decrypted to anyway is how padding oracles are built.
pub fn open(gpa: Allocator, keys: Keys, side: Side, seq: u64, sealed: []const u8) ![]u8 {
    const key, const iv = keys.of(side);
    const record = try readRecord(sealed);
    if (record.body.len < Aead.tag_length) return error.Incomplete;
    const cipher_len = record.body.len - Aead.tag_length;
    // defer, not errdefer: this buffer is scratch on every path. The content is copied out at the end, so the
    // success path frees it too - and an errdefer beside a manual free on an error path frees it twice.
    const out = try gpa.alloc(u8, cipher_len);
    defer gpa.free(out);
    const tag: [Aead.tag_length]u8 = record.body[cipher_len..][0..Aead.tag_length].*;
    Aead.decrypt(
        out,
        record.body[0..cipher_len],
        tag,
        sealed[0..std.crypto.tls.record_header_len],
        nonce(iv, seq),
        key,
    ) catch return error.AuthenticationFailed;
    // Strip TLSInnerPlaintext: zero or more padding zeros, then the byte naming the real content type. Reading
    // backwards is the only way, which is why the padding is zeros and the type byte is last.
    var end = out.len;
    while (end > 0 and out[end - 1] == 0) end -= 1;
    if (end == 0) return error.BadRecord; // nothing but padding: no content type, so nothing says what this was
    const content_type = out[end - 1];
    if (content_type != @intFromEnum(std.crypto.tls.ContentType.application_data)) return error.UnexpectedContentType;
    // A fresh buffer of the right size rather than a shortened slice of this one: freeing a slice that is not
    // the whole allocation is the caller's problem later, and a copy here costs nothing worth the risk.
    return gpa.dupe(u8, out[0 .. end - 1]);
}
// #endregion records

test "a record whose inner type is not application data is refused, and frees once" {
    const gpa = std.testing.allocator;
    const keys = schedule(@splat(7), sha("t"));
    const key, const iv = keys.of(.client);
    // Build a record by hand whose hidden content type is alert (21) rather than application_data.
    const inner = [_]u8{ 'h', 'i', 21 };
    var out: [std.crypto.tls.record_header_len + inner.len + 16]u8 = undefined;
    out[0] = @intFromEnum(std.crypto.tls.ContentType.application_data);
    out[1] = 0x03;
    out[2] = 0x03;
    std.mem.writeInt(u16, out[3..5], inner.len + 16, .big);
    var tag: [16]u8 = undefined;
    const body = out[std.crypto.tls.record_header_len..];
    Aead.encrypt(body[0..inner.len], &tag, &inner, out[0..std.crypto.tls.record_header_len], nonce(iv, 0), key);
    @memcpy(body[inner.len..], &tag);
    // The testing allocator fails this test if the error path frees the buffer twice.
    try std.testing.expectError(error.UnexpectedContentType, open(gpa, keys, .client, 0, &out));
}

test "a record that decrypts to nothing but padding is refused, and frees once" {
    const gpa = std.testing.allocator;
    const keys = schedule(@splat(7), sha("t"));
    const key, const iv = keys.of(.client);
    const inner = [_]u8{ 0, 0, 0 }; // all padding, so no byte says what this was
    var out: [std.crypto.tls.record_header_len + inner.len + 16]u8 = undefined;
    out[0] = @intFromEnum(std.crypto.tls.ContentType.application_data);
    out[1] = 0x03;
    out[2] = 0x03;
    std.mem.writeInt(u16, out[3..5], inner.len + 16, .big);
    var tag: [16]u8 = undefined;
    const body = out[std.crypto.tls.record_header_len..];
    Aead.encrypt(body[0..inner.len], &tag, &inner, out[0..std.crypto.tls.record_header_len], nonce(iv, 0), key);
    @memcpy(body[inner.len..], &tag);
    try std.testing.expectError(error.BadRecord, open(gpa, keys, .client, 0, &out));
}
