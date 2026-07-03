const std = @import("std");
const builtin = @import("builtin");

const reload = @import("reloader.zig").reload;

extern fn dummypassthru(i32) i32;

pub fn main(init: std.process.Init) !void {
    const allocator = init.gpa;
    _ = allocator; // autofix

    if (comptime builtin.target.os.tag != .linux) @panic("only for linux!!!!");

    try reload(init.io, init.arena.allocator(), init.minimal.args, init.environ_map);

    std.debug.print("HIIII!!!", .{});
}
