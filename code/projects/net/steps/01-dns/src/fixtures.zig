//! Real DNS packets, kept as bytes so the tests never need a network.
//!
//! Every one of these is laid out the same way: a 12-byte header, then the question, then the answers. The offsets
//! in the comments are what the compression pointers point at, so changing a byte above a pointer moves what it
//! finds.

/// A reply to "what is the address of www.example.com?", with one answer: 93.184.216.34, good for an hour.
/// The answer's name is the pointer 0xC00C, back to the question's name at offset 12, which is what a real
/// server sends rather than spelling the name out twice.
pub const a_response = [_]u8{
    0x12, 0x34, // id
    0x81, 0x80, // an answer, recursion asked for and available
    0x00, 0x01, // one question
    0x00, 0x01, // one answer
    0x00, 0x00, // no authority records
    0x00, 0x00, // no additional records
    // the question, from offset 12
    3,    'w',  'w', 'w',
    7,    'e',  'x', 'a',
    'm',  'p',  'l', 'e',
    3,    'c',  'o', 'm',
    0,    0x00, 0x01, // type A
    0x00, 0x01, // class IN
    // the answer, from offset 33
    0xc0, 0x0c, // the name: a pointer to offset 12
    0x00, 0x01, // type A
    0x00, 0x01, // class IN
    0x00, 0x00, 0x0e, 0x10, // 3600 seconds
    0x00, 0x04, // four bytes of address
    93,   184,  216, 34,
};

/// The same reply, except the answer is for mail.example.com and its name is only half a pointer: the label
/// "mail", then 0xC010, which is offset 16 — the "example" inside the question. A name can end in a pointer to
/// the tail of another name, and a resolver that only handles whole-name pointers gets this one wrong.
pub const compressed_response = [_]u8{
    0x12, 0x34,
    0x81, 0x80,
    0x00, 0x01,
    0x00, 0x01,
    0x00, 0x00,
    0x00, 0x00,
    3,    'w',
    'w',  'w',
    7,    'e',
    'x',  'a',
    'm',  'p',
    'l',  'e',
    3,    'c',
    'o',  'm',
    0,    0x00,
    0x01, 0x00,
    0x01,
    // the answer: "mail" then a pointer to offset 16, "example.com"
    4,
    'm',  'a',
    'i',  'l',
    0xc0, 0x10,
    0x00, 0x01,
    0x00, 0x01,
    0x00, 0x00,
    0x0e, 0x10,
    0x00, 0x04,
    93,   184,
    216,  34,
};

/// An answer whose name is the pointer 0xC021 — offset 33, which is the pointer itself. Following it arrives
/// where it started, for ever. A resolver has to stop; this is not a packet any server sends by accident.
pub const looping_pointer = [_]u8{
    0x12, 0x34,
    0x81, 0x80,
    0x00, 0x01,
    0x00, 0x01,
    0x00, 0x00,
    0x00, 0x00,
    3,    'w',
    'w',  'w',
    7,    'e',
    'x',  'a',
    'm',  'p',
    'l',  'e',
    3,    'c',
    'o',  'm',
    0,    0x00,
    0x01, 0x00,
    0x01,
    // the answer, at offset 33: a pointer to offset 33
    0xc0, 0x21,
    0x00, 0x01,
    0x00, 0x01,
    0x00, 0x00,
    0x0e, 0x10,
    0x00, 0x04,
    93,   184,
    216,  34,
};

/// A header that claims five answers and carries one. The count is two bytes a sender chooses; believing it and
/// reading on walks off the end of the packet.
pub const lying_count = [_]u8{
    0x12, 0x34,
    0x81, 0x80,
    0x00, 0x01,
    0x00, 0x05, // five answers, says the header
    0x00, 0x00,
    0x00, 0x00,
    3,    'w',
    'w',  'w',
    7,    'e',
    'x',  'a',
    'm',  'p',
    'l',  'e',
    3,    'c',
    'o',  'm',
    0,    0x00,
    0x01, 0x00,
    0x01,
    0xc0, 0x0c,
    0x00, 0x01,
    0x00, 0x01,
    0x00, 0x00,
    0x0e, 0x10,
    0x00, 0x04,
    93,   184,
    216,  34,
};

/// A reply with the truncation bit set and no answers: the server's answer did not fit in a datagram. The reply
/// is not an error and not the answer either — it means "ask me again over TCP".
pub const truncated_response = [_]u8{
    0x12, 0x34,
    0x83, 0x80, // the 0x02 in the third byte is the truncation bit
    0x00, 0x01,
    0x00, 0x00, // no answers here; they are waiting on a TCP query
    0x00, 0x00,
    0x00, 0x00,
    3,    'w',
    'w',  'w',
    7,    'e',
    'x',  'a',
    'm',  'p',
    'l',  'e',
    3,    'c',
    'o',  'm',
    0,    0x00,
    0x01, 0x00,
    0x01,
};

/// A name whose labels are each legal - 63 bytes is the most a label may hold - but which together run past the
/// 255 bytes a whole name is allowed. Nothing here is a pointer and nothing loops: it is simply longer than a
/// name may be, and a parser with no total to check against will happily build all of it.
pub const overlong_name = [_]u8{
    0x12, 0x34,
    0x81, 0x80,
    0x00, 0x01,
    0x00, 0x00,
    0x00, 0x00,
    0x00, 0x00,
    63, 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a',
    63, 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a',
    63, 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a',
    63, 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a',
    63, 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a', 'a',
    0,
    0x00, 0x01,
    0x00, 0x01,
};

/// The cycle a hop count alone does not stop: at offset 33 the label "mail", then at 38 a pointer back to 33.
/// Every time round adds four more bytes to the name, and the pointer always points backwards from itself, so a
/// rule that only demands pointers go back still follows this one for ever.
pub const label_then_pointer = [_]u8{
    0x12, 0x34,
    0x81, 0x80,
    0x00, 0x01,
    0x00, 0x01,
    0x00, 0x00,
    0x00, 0x00,
    3,    'w',
    'w',  'w',
    7,    'e',
    'x',  'a',
    'm',  'p',
    'l',  'e',
    3,    'c',
    'o',  'm',
    0,    0x00,
    0x01, 0x00,
    0x01,
    // offset 33: a label, then a pointer back to offset 33
    4,
    'm',  'a',
    'i',  'l',
    0xc0, 0x21,
    0x00, 0x01,
    0x00, 0x01,
    0x00, 0x00,
    0x0e, 0x10,
    0x00, 0x04,
    93,   184,
    216,  34,
};
