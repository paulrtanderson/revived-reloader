const std = @import("std");

pub fn build(b: *std.Build) void {
    const optimize = b.standardOptimizeOption(.{});
    const target = b.standardTargetOptions(
        .{ .default_target = .{ .os_tag = .linux } },
    );

    // we want to produce a dummy dynamic library to trick the linker into making a valid executable
    const dummy_module = b.createModule(.{
        .root_source_file = b.path("src/foo.zig"),
        .target = target,
        .optimize = optimize,
    });
    const dummy_library = b.addLibrary(.{
        .name = "foo",
        .linkage = .dynamic,
        .root_module = dummy_module,
    });
    b.installArtifact(dummy_library);

    const root_module = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    // we link against this dummy library so that ...
    root_module.linkLibrary(dummy_library);

    const exe = b.addExecutable(.{
        .name = "app",
        .root_module = root_module,
    });
    b.installArtifact(exe);

    const check_exe = b.addExecutable(.{
        .name = "check",
        .root_module = root_module,
    });
    const check_tests = b.addTest(.{
        .root_module = check_exe.root_module,
    });
    const check = b.step("check", "Check if the app compiles");
    check.dependOn(&check_exe.step);
    check.dependOn(&check_tests.step);
}
