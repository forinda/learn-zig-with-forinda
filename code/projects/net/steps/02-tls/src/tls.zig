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

test "the key schedule agrees with the one std uses to talk to real servers" {
    // `std.crypto.tls.hkdfExpandLabel` is what `std.crypto.tls.Client` derives its keys with, so agreeing with it
    // is agreeing with an implementation that completes handshakes against real servers.
    const secret: [32]u8 = @splat(0x0b);
    const hash = Sha256.hash("a transcript", &.{}, .{});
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
    const transcript = Sha256.hash("client hello | server hello", &.{}, .{});
    const a = schedule(shared_c, transcript);
    const b = schedule(shared_s, transcript);
    try std.testing.expectEqualSlices(u8, &b.client_key, &a.client_key);
    try std.testing.expectEqualSlices(u8, &b.server_key, &a.server_key);
    // The two directions must not share a key: one key for both would let a record be replayed back.
    try std.testing.expect(!std.mem.eql(u8, &a.client_key, &a.server_key));
}

test "a different transcript gives different keys" {
    const shared: [32]u8 = @splat(7);
    const a = schedule(shared, Sha256.hash("one hello", &.{}, .{}));
    const b = schedule(shared, Sha256.hash("another hello", &.{}, .{}));
    try std.testing.expect(!std.mem.eql(u8, &a.client_key, &b.client_key));
}

test "a sealed record opens to what went in" {
    const gpa = std.testing.allocator;
    const keys = schedule(@splat(3), Sha256.hash("hello", &.{}, .{}));
    const message = "the quick brown fox jumps over the lazy dog, ten times over, at some length";
    const sealed = try seal(gpa, keys, 0, message);
    defer gpa.free(sealed);
    const opened = try open(gpa, keys, 0, sealed);
    defer gpa.free(opened);
    try std.testing.expectEqualStrings(message, opened);
}

test "a record claiming more bytes than arrived is refused" {
    // Five bytes of header saying 300 bytes follow, and ten that did.
    const short = [_]u8{ 0x17, 0x03, 0x03, 0x01, 0x2c } ++ [_]u8{0} ** 10;
    try std.testing.expectError(error.Incomplete, readRecord(&short));
}

test "a record longer than the maximum is refused" {
    var header: [5]u8 = .{ 0x17, 0x03, 0x03, 0, 0 };
    std.mem.writeInt(u16, header[3..5], std.crypto.tls.max_ciphertext_len + 1, .big);
    try std.testing.expectError(error.RecordTooBig, readRecord(&header));
}

test "a sealed record opened with the wrong sequence fails" {
    const gpa = std.testing.allocator;
    const keys = schedule(@splat(3), Sha256.hash("hello", &.{}, .{}));
    const sealed = try seal(gpa, keys, 0, "attack at dawn");
    defer gpa.free(sealed);
    try std.testing.expectError(error.AuthenticationFailed, open(gpa, keys, 1, sealed));
}

// #region schedule
/// The four things a connection needs once the handshake is done: a key and a starting nonce each way.
pub const Keys = struct {
    client_key: [Aead.key_length]u8,
    server_key: [Aead.key_length]u8,
    client_iv: [Aead.nonce_length]u8,
    server_iv: [Aead.nonce_length]u8,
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
pub fn schedule(shared: [32]u8, transcript: [Sha256.digest_length]u8) Keys {
    const early = Hkdf.extract(&.{0}, &[_]u8{0} ** 32);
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
    return Sha256.hash("", &.{}, .{});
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
pub fn seal(gpa: Allocator, keys: Keys, seq: u64, plain: []const u8) ![]u8 {
    const total = std.crypto.tls.record_header_len + plain.len + Aead.tag_length;
    const out = try gpa.alloc(u8, total);
    errdefer gpa.free(out);
    out[0] = @intFromEnum(std.crypto.tls.ContentType.application_data);
    out[1] = 0x03;
    out[2] = 0x03;
    std.mem.writeInt(u16, out[3..5], @intCast(plain.len + Aead.tag_length), .big);
    const body = out[std.crypto.tls.record_header_len..];
    var tag: [Aead.tag_length]u8 = undefined;
    // The header is authenticated but not encrypted: changing the length in flight breaks the tag.
    Aead.encrypt(body[0..plain.len], &tag, plain, out[0..std.crypto.tls.record_header_len], nonce(keys.client_iv, seq), keys.client_key);
    @memcpy(body[plain.len..], &tag);
    return out;
}

/// Decrypts one record, or fails. There is no third outcome: a record whose tag does not match is not partly
/// readable, and returning what it decrypted to anyway is how padding oracles are built.
pub fn open(gpa: Allocator, keys: Keys, seq: u64, sealed: []const u8) ![]u8 {
    const record = try readRecord(sealed);
    if (record.body.len < Aead.tag_length) return error.Incomplete;
    const cipher_len = record.body.len - Aead.tag_length;
    const out = try gpa.alloc(u8, cipher_len);
    errdefer gpa.free(out);
    const tag: [Aead.tag_length]u8 = record.body[cipher_len..][0..Aead.tag_length].*;
    Aead.decrypt(
        out,
        record.body[0..cipher_len],
        tag,
        sealed[0..std.crypto.tls.record_header_len],
        nonce(keys.client_iv, seq),
        keys.client_key,
    ) catch return error.AuthenticationFailed;
    return out;
}
// #endregion records
