const std = @import("std");
const assert = std.debug.assert;
const core = @import("core.zig");

const Uuid = core.Uuid;
const clock_and_version = 0x00000000000000800080000000000000;

inline fn makeMask(comptime T: type, comptime bits: u8, comptime skip: u8) T {
    const dest_bits = @typeInfo(T).int.bits;
    return @as(T, std.math.maxInt(@Int(.unsigned, bits))) << (dest_bits - bits - skip);
}

/// Create a custom version 8 UUID.
pub fn new(custom: u122) Uuid {
    //   0                   1                   2                   3
    //   0 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0 1
    //  +-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
    //  |                           custom_a                            |
    //  +-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
    //  |          custom_a             |  var  |       custom_b        |
    //  +-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
    //  |var|                        custom_c                           |
    //  +-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
    //  |                            custom_c                           |
    //  +-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+

    // Split the custom data into three parts of 48, 12, and 62 bytes
    const custom_a: Uuid = custom & makeMask(u122, 48, 0);
    const custom_b: Uuid = custom & makeMask(u122, 12, 48);
    const custom_c: Uuid = custom & makeMask(u122, 62, 60);

    // Build up the data part, shifting a and b towards the most significant bit.
    var uuid = custom_a << 6 | custom_b << 2 | custom_c;
    // swap the bytes
    uuid = @byteSwap(uuid);
    // We don't zero out the var fields, as they were zero to begin with
    uuid |= clock_and_version;
    return uuid;
}

/// Create a new Uuid based on the given bytes.
/// Assumes that the bytes are in big endian order.
/// Returns an error if the most significant byte is >= 4.
pub fn newBytes(custom: *const [16]u8) !Uuid {
    if (custom[0] >= 4) {
        return error.ValueTooLarge;
    }
    const uuid = std.mem.bigToNative(u128, std.mem.bytesToValue(u128, custom));

    return new(@truncate(uuid));
}

/// Get the custom data used to create the version 8 Uuid
pub fn getCustom(uuid: Uuid) u122 {
    const swapped = @byteSwap(uuid);
    const custom_a = swapped & makeMask(Uuid, 48, 0);
    const custom_b = swapped & makeMask(Uuid, 12, 52);
    const custom_c = swapped & makeMask(Uuid, 62, 66);

    return @truncate((custom_a >> 6) | (custom_b >> 2) | custom_c);
}

/// Get the big-endian byte array representation of
/// the custom data used to create the version 8 Uuid
pub fn getCustomBytes(uuid: Uuid) [16]u8 {
    return std.mem.toBytes(std.mem.nativeToBig(u128, getCustom(uuid)));
}

/// Generate a name based UUID using a custom hashing algorithm
/// following the example in RFC9562 Appendix B.2.
/// Asserts that H provides a digest length of at least 16 bytes (128 bits).
pub fn newNameBased(
    comptime H: type,
    namespace: Uuid,
    name: []const u8,
    options: H.Options,
) Uuid {
    assert(H.digest_length >= 16);

    const digest = core.hash(H, namespace, name, options);
    const uuid = std.mem.nativeToBig(u128, std.mem.bytesToValue(u128, digest[0..16]));
    const custom_a = uuid & makeMask(Uuid, 48, 0);
    const custom_b = uuid & makeMask(Uuid, 12, 52);
    const custom_c = uuid & makeMask(Uuid, 62, 66);

    return clock_and_version | std.mem.bigToNative(u128, custom_a | custom_b | custom_c);
}

test "B.2 Example of a name-based UUIDv8 Value (rfc9562)" {
    const urn = @import("urn.zig");

    const dns = urn.deserialize("6ba7b810-9dad-11d1-80b4-00c04fd430c8") catch unreachable;
    const name = "www.example.com";

    const uuidv8 = newNameBased(std.crypto.hash.sha2.Sha256, dns, name, .{});
    const urnv8 = urn.serialize(uuidv8);

    try std.testing.expectEqualStrings("5c146b14-3c52-8afd-938a-375d0df1fbf6", &urnv8);

    try std.testing.expectEqual(core.Version.custom, core.version(uuidv8));
}

test "create a version 8 UUID" {
    const urn = @import("urn.zig");

    const test_data: u122 = @truncate(0x000102030405060708090a0b0c0d0ec0);
    const uuidv8 = new(test_data);
    const urnv8 = urn.serialize(uuidv8);
    try std.testing.expectEqualStrings("004080c1-0141-881c-8809-0a0b0c0d0ec0", &urnv8);

    const extracted_u122 = getCustom(uuidv8);
    try std.testing.expectEqual(test_data, extracted_u122);

    const test_bytes = std.mem.toBytes(std.mem.nativeToBig(u128, test_data));
    const uuidv8_bytes = try newBytes(&test_bytes);
    try std.testing.expectEqual(uuidv8, uuidv8_bytes);

    const extracted_bytes = getCustomBytes(uuidv8_bytes);
    try std.testing.expectEqualStrings(&test_bytes, &extracted_bytes);

    var max_val: u128 = std.math.maxInt(u122);
    var max_bytes = std.mem.toBytes(std.mem.nativeToBig(u128, max_val));
    _ = newBytes(&max_bytes) catch try std.testing.expect(false);

    max_val += 1;
    max_bytes = std.mem.toBytes(std.mem.nativeToBig(u128, max_val));
    try std.testing.expectError(error.ValueTooLarge, newBytes(&max_bytes));
}
