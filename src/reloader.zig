const std = @import("std");
const DetectError = std.zig.system.DetectError;
const debug = std.debug;
const log = std.log;
const assert = debug.assert;
const builtin = @import("builtin");
const target = builtin.target;

const DlHandle = opaque {
    fn sym(handle: *DlHandle, symbol: [*:0]const u8, comptime Fn: type) ?Fn {
        const addr = handle.symAddr(symbol);
        if (addr == 0) return null;
        return @ptrFromInt(addr);
    }
    fn symAddr(handle: *DlHandle, symbol: [*:0]const u8) usize {
        const dlsym = @extern(DlSymFn, .{
            .name = "dlsym",
            .linkage = .Weak,
        }).?;
        return dlsym(handle, symbol);
    }
};
const DlOpenFn = fn (name: [*:0]const u8, flags: c_int) callconv(.c) ?*DlHandle;
const DlSymFn = fn (handle: *DlHandle, symbol: [*:0]const u8) callconv(.c) usize;
const DlErrorFn = fn () callconv(.c) [*:0]const u8;
const ExitFn = fn (code: c_int) callconv(.c) noreturn;
const LibCStartMainFn = fn (
    main: fn (c_int, [*:null]const ?[*:0]const u8, [*:null]const ?[*:0]const u8) callconv(.c) c_int,
    argc: c_int,
    argv: [*:null]const ?[*:0]const u8,
) c_int;

const backup_preload_env_var = "RELOADER_OLD_PRELOAD";
const ReloadError = DetectError || std.mem.Allocator.Error || error{NoDynamicLinker};

var dlopen: *const DlOpenFn = undefined;

pub fn reload(
    io: std.Io,
    arena: std.mem.Allocator,
    args: std.process.Args,
    env: *std.process.Environ.Map,
) ReloadError!void {
    comptime assert(target.os.tag == .linux);

    const info = try std.zig.system.resolveTargetQuery(io, .{});

    log.debug("detecting whether we are running in the dynamic linker", .{});
    dlopen = @extern(*const DlOpenFn, .{
        .name = "dlopen",
        .linkage = .weak,
    }) orelse {
        log.debug("we're not. detecting the dynamic linker path", .{});

        const dyld_path = info.dynamic_linker.get() orelse return error.NoDynamicLinker;
        const dyld_z = try arena.dupeSentinel(u8, dyld_path, null);

        if (env.get("LD_PRELOAD")) |preload| env.put(backup_preload_env_var, preload);

        const lib_names = "libdl.so.2 libpthread.so.0";
        debug.print("setting LD_PRELOAD TO {s}", .{lib_names});
        try env.put("LD_PRELOAD", lib_names);

        log.debug("dyld_path={s}", .{dyld_path});
        const argv = try arena.allocSentinel(?[*:0]const u8, std.os.argv.len + 1, null);
        argv[0] = dyld_z;

        var args_iterator = args.iterate();
        var i = 1;
        while (args_iterator.next()) |arg| : (i += 1) argv[i] = arg;

        try std.process.replace(io, .{
            .argv = args.toSlice(arena),
            .environ_map = env,
        });
    };
    _ = &dlopen; // autofix

    if (env.get(backup_preload_env_var)) |backup_preload| {
        log.debug("returning preload to backup: {s}", .{backup_preload});
        try env.put("LD_PRELOAD", backup_preload);
        assert(env.swapRemove(backup_preload_env_var));
    }

    log.debug("We are!", .{});


    
}
