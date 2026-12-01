//! A kernel: it runs in machine mode, starts a program in user mode, and from then on runs only when a trap brings
//! it back: a system call (`ecall`), or the program doing something it may not.

const std = @import("std");

const uart: [*]volatile u8 = @ptrFromInt(0x1000_0000);
const finisher: *volatile u32 = @ptrFromInt(0x0010_0000);
// #region clint
/// The CLINT's timer, at QEMU virt's addresses: the time now, and when to interrupt.
const mtime: *volatile u64 = @ptrFromInt(0x0200_bff8);
const mtimecmp: *volatile u64 = @ptrFromInt(0x0200_4000);
/// Between timer interrupts: 100 000 ticks (100 000 instructions on rv; 10 ms on QEMU's 10 MHz clock).
const interval = 100_000;
// #endregion clint

export fn _start() linksection(".text.start") callconv(.naked) noreturn {
    asm volatile (
        \\ la sp, stack_top
        \\ call kmain
    );
}

var last_printed: u8 = '\n';

fn putc(c: u8) void {
    while (uart[5] & 0x20 == 0) {}
    uart[0] = c;
    last_printed = c;
}

/// Starts a new line unless the console is already at the start of one.
fn newLine() void {
    if (last_printed != '\n') putc('\n');
}

fn print(text: []const u8) void {
    for (text) |c| putc(c);
}

fn printHex(n: u32) void {
    print("0x");
    var shift: u5 = 28;
    while (true) : (shift -= 4) {
        putc("0123456789abcdef"[n >> shift & 0xf]);
        if (shift == 0) break;
    }
}

fn powerOff() noreturn {
    finisher.* = 0x5555;
    while (true) {}
}

// #region frame
/// The program's registers, saved on a trap so the kernel can use the CPU and then put them all back: x1 to x31 at
/// 4 bytes each (x0 is always zero; its place is unused).
const Frame = extern struct { x: [32]u32 = @splat(0) };
// #endregion frame

// #region processes
/// A process: its saved registers, where it was (pc), whether it has exited, and a name for the console.
const Process = struct {
    frame: Frame = .{},
    pc: u32,
    done: bool = false,
    name: u8,
};

var stacks: [2][4096]u8 align(16) = undefined;
var processes = [_]Process{ .{ .pc = 0, .name = 'A' }, .{ .pc = 0, .name = 'B' } };
var current: usize = 0;
var switches: u32 = 0;
// #endregion processes

// #region save
/// "sw x1, 4(t6)" ... "sw x30, 120(t6)": written at compile time rather than by hand.
fn eachRegister(comptime op: []const u8) []const u8 {
    @setEvalBranchQuota(100_000); // formatting 30 lines at compile time takes more steps than the default allows
    comptime var text: []const u8 = "";
    inline for (1..31) |r| text = text ++ std.fmt.comptimePrint("{s} x{d}, {d}(t6)\n", .{ op, r, r * 4 });
    return text;
}

/// Where every trap lands. t6 is swapped with mscratch (which holds the frame's address), so there's one free
/// register to save the others through; then the kernel's handler runs on the kernel's stack; then everything is
/// put back and `mret` returns to the program as if nothing had happened.
fn trapEntry() align(4) callconv(.naked) void {
    asm volatile ("csrrw t6, mscratch, t6\n" ++ eachRegister("sw") ++
            \\ csrr t5, mscratch
            \\ sw t5, 124(t6)
            \\ csrw mscratch, t6
            \\ la sp, stack_top
            \\ mv a0, t6
            \\ call handleTrap
            \\ csrr t6, mscratch
        ++ "\n" ++ eachRegister("lw") ++
            \\ lw t6, 124(t6)
            \\ mret
    );
}
// #endregion save

// #region handle
/// The kernel's side of a trap. A timer interrupt switches to the next process; a system call is served for the
/// process that made it; anything else stops that process.
export fn handleTrap(f: *Frame) callconv(.c) void {
    const cause = csrRead("mcause");
    const at = csrRead("mepc");
    if (cause == 0x8000_0007) { // the timer: the running process has had its turn
        mtimecmp.* = mtime.* + interval;
        processes[current].pc = at;
        return schedule();
    }
    if (cause == 8) {
        csrWrite("mepc", at + 4); // return after the ecall, not to it
        return systemCall(f);
    }
    print("kernel: process ");
    putc(processes[current].name);
    print(" was stopped: cause ");
    printHex(cause);
    print("\n");
    exitCurrent();
}
// #endregion handle

// #region schedule
/// Round robin: the next process that hasn't exited gets the CPU. Its frame becomes the one the trap code restores
/// from (mscratch), and its pc where mret goes. If none is left, the machine switches off.
fn schedule() void {
    for (1..processes.len + 1) |n| {
        const next = (current + n) % processes.len;
        if (processes[next].done) continue;
        if (next != current) switches += 1;
        current = next;
        csrWrite("mscratch", @intFromPtr(&processes[next].frame));
        csrWrite("mepc", processes[next].pc);
        return;
    }
    print("kernel: every process has exited, after ");
    printHex(switches);
    print(" switches\n");
    powerOff();
}
// #endregion schedule

fn exitCurrent() void {
    processes[current].done = true;
    schedule();
}

// #region syscalls
/// The system call number in a7, arguments in a0 to a2, the result back in a0: Linux's convention on RISC-V, and
/// Linux's numbers for write (64) and exit (93).
fn systemCall(f: *Frame) void {
    const a0 = f.x[10];
    switch (f.x[17]) {
        64 => { // write(fd, buffer, length): the program's bytes, to the serial port
            const bytes: [*]const u8 = @ptrFromInt(f.x[11]);
            print(bytes[0..f.x[12]]);
            f.x[10] = f.x[12];
        },
        93 => { // exit(code)
            newLine(); // the processes' letters share the line
            print("kernel: process ");
            putc(processes[current].name);
            print(" exited with ");
            printHex(a0);
            print("\n");
            exitCurrent();
        },
        else => f.x[10] = @bitCast(@as(i32, -38)), // ENOSYS: no such system call
    }
}
// #endregion syscalls

fn csrRead(comptime name: []const u8) u32 {
    return asm volatile ("csrr %[v], " ++ name
        : [v] "=r" (-> u32),
    );
}

fn csrWrite(comptime name: []const u8, value: u32) void {
    asm volatile ("csrw " ++ name ++ ", %[v]"
        :
        : [v] "r" (value),
    );
}

var user_stack: [4096]u8 align(16) = undefined;

// #region kmain
export fn kmain() noreturn {
    print("kernel: starting two processes\n");
    processes[0].pc = @intFromPtr(&programA);
    processes[1].pc = @intFromPtr(&programB);
    for (&processes, &stacks) |*p, *stack| p.frame.x[2] = @intFromPtr(stack) + stack.len; // x2 is sp
    csrWrite("pmpaddr0", 0xffff_ffff); // QEMU checks memory protection for user mode: allow everything
    csrWrite("pmpcfg0", 0x1f);
    csrWrite("mtvec", @intFromPtr(&trapEntry));
    mtimecmp.* = mtime.* + interval;
    csrWrite("mie", 0x80); // timer interrupts on
    csrWrite("mscratch", @intFromPtr(&processes[0].frame));
    csrWrite("mepc", processes[0].pc);
    csrWrite("mstatus", 0); // MPP = 0: mret goes to user mode
    asm volatile (
        \\ mv sp, %[stack]
        \\ mret
        :
        : [stack] "r" (processes[0].frame.x[2]),
    );
    unreachable;
}
// #endregion kmain

// #region user
/// The program, in user mode. It can't touch the serial port's settings or the control registers: everything goes
/// through system calls.
fn write(text: []const u8) void {
    _ = asm volatile ("ecall"
        : [ret] "={a0}" (-> u32),
        : [n] "{a7}" (64),
          [fd] "{a0}" (1),
          [buf] "{a1}" (@intFromPtr(text.ptr)),
          [len] "{a2}" (text.len),
        : .{ .memory = true });
}

fn exit(code: u32) noreturn {
    asm volatile ("ecall"
        :
        : [n] "{a7}" (93),
          [code] "{a0}" (code),
    );
    unreachable;
}

/// Each process prints its letter six times, with a stretch of busy work between (about a tick's worth), then exits.
/// Neither ever gives the CPU away: the timer decides who runs.
fn work(letter: []const u8) noreturn {
    for (0..6) |_| {
        write(letter);
        var spin: u32 = 0;
        const s: *volatile u32 = &spin;
        while (s.* < 20_000) s.* += 1;
    }
    exit(0);
}

fn programA() callconv(.c) noreturn {
    work("A");
}

fn programB() callconv(.c) noreturn {
    work("B");
}
// #endregion user
