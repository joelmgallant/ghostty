//! Pure decisions about when the renderer must keep animating.
//! No renderer state lives here, so every rule is unit-testable.
const std = @import("std");
const configpkg = @import("../config.zig");

/// Everything the custom shader animation decision depends on.
pub const ShaderAnimationInput = struct {
    mode: configpkg.CustomShaderAnimation,
    focused: bool,
    /// Milliseconds since the rendered cursor last changed position or
    /// colour, or null if it has not changed since the renderer started.
    since_cursor_change_ms: ?u64,
    /// How long `.cursor` mode keeps animating after a cursor change.
    cursor_window_ms: u64,
    /// Redraw cadence while animating.
    interval_ms: u64,
};

/// Delay in milliseconds until the next custom shader redraw, or null
/// if the shader does not need to animate right now.
pub fn customShaderDelay(input: ShaderAnimationInput) ?u64 {
    return switch (input.mode) {
        .false => null,
        .always => input.interval_ms,
        .true => if (input.focused) input.interval_ms else null,
        .cursor => cursor: {
            if (!input.focused) break :cursor null;
            const since_ms = input.since_cursor_change_ms orelse break :cursor null;
            break :cursor if (since_ms < input.cursor_window_ms) input.interval_ms else null;
        },
    };
}

test "customShaderDelay: false never animates" {
    try expectDelay(null, .{ .mode = .false, .focused = true, .since_cursor_change_ms = 0 });
}

test "customShaderDelay: true animates only while focused" {
    try expectDelay(8, .{ .mode = .true, .focused = true, .since_cursor_change_ms = null });
    try expectDelay(null, .{ .mode = .true, .focused = false, .since_cursor_change_ms = 0 });
}

test "customShaderDelay: always animates regardless of focus" {
    try expectDelay(8, .{ .mode = .always, .focused = false, .since_cursor_change_ms = null });
}

test "customShaderDelay: cursor animates inside the window after a change" {
    try expectDelay(8, .{ .mode = .cursor, .focused = true, .since_cursor_change_ms = 0 });
    try expectDelay(8, .{ .mode = .cursor, .focused = true, .since_cursor_change_ms = 749 });
}

test "customShaderDelay: cursor stops once the window has elapsed" {
    try expectDelay(null, .{ .mode = .cursor, .focused = true, .since_cursor_change_ms = 750 });
    try expectDelay(null, .{ .mode = .cursor, .focused = true, .since_cursor_change_ms = 60_000 });
}

test "customShaderDelay: cursor idles before any cursor change" {
    try expectDelay(null, .{ .mode = .cursor, .focused = true, .since_cursor_change_ms = null });
}

test "customShaderDelay: cursor is focus-gated like true" {
    try expectDelay(null, .{ .mode = .cursor, .focused = false, .since_cursor_change_ms = 0 });
}

/// Cases fix the window at 750 ms and the interval at 8 ms so the
/// table above reads as just mode, focus and elapsed time.
const TestCase = struct {
    mode: configpkg.CustomShaderAnimation,
    focused: bool,
    since_cursor_change_ms: ?u64,
};

fn expectDelay(expected: ?u64, case: TestCase) !void {
    const actual = customShaderDelay(.{
        .mode = case.mode,
        .focused = case.focused,
        .since_cursor_change_ms = case.since_cursor_change_ms,
        .cursor_window_ms = 750,
        .interval_ms = 8,
    });
    try std.testing.expectEqual(expected, actual);
}
