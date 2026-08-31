const std = @import("std");
const core = @import("core.zig");

const Uuid = core.Uuid;

/// Create a custom version 8 UUID.
pub fn new(custom: *const [16]u8) Uuid {
    var uuid: Uuid = std.mem.bytesToValue(u128, custom);

    // Set the two most significant bits of the
    // clock_seq_hi_and_reserved to zero and one.
    // Set the four most significant bits of the
    // time_hi_and_version field to the 4-bit version number.
    uuid &= 0xffffffffffffff3fff0fffffffffffff;
    uuid |= 0x00000000000000800080000000000000;
    return uuid;
}

/// Generate a time based UUID for a custom timestamp
/// following the example in RFC9562 Appendix B.1.
pub fn newTimeBased(io: std.Io, timestamp: i64) Uuid {
    var s = [_]u8{0} ** 16;

    // Truncate the timestamp to it's least significant 60 bits
    var truncated_ts = std.mem.nativeToBig(i64, (timestamp & 0xfffffffffffffff) << 4);
    var ts_bytes = std.mem.asBytes(&truncated_ts);

    // Check the byte order of the timestamp
    // and set the first 48 bits.
    @memcpy(s[0..6], ts_bytes[0..6]);

    // Skip the 4 version bits, and set the next 12 bits.
    truncated_ts = truncated_ts >> 4;
    @memcpy(s[6..8], ts_bytes[6..8]);

    // Fill the rest of the bits randomly.
    io.random(s[8..]);
    // Set var and the 2 bits after it to 0
    s[8] &= 0x0f;

    return new(&s);
}

/// Generate a name based UUID using a custom hashing algorithm
/// following the example in RFC9562 Appendix B.2.
pub fn newNameBased(
    comptime H: type,
    namespace: Uuid,
    name: []const u8,
    options: H.Options,
) Uuid {
    var hasher = H.init(options);
    hasher.update(std.mem.asBytes(&namespace));
    hasher.update(name);

    var digest: [H.digest_length]u8 = undefined;
    hasher.final(&digest);

    if (H.digest_length < 16) {
        const s: 16[u8] = undefined;
        @memcpy(s[0..H.digest_length], digest);
        @memset(s[H.digest_length], 0);
        return new(s);
    } else {
        return new(digest[0..16]);
    }
}

test "B.1 Example of a name-based UUIDv8 Value (rfc9562)" {
    const urn = @import("urn.zig");

    const ts = 0x2489E9AD2EE2E00;
    const uuidv8 = newTimeBased(std.testing.io, ts);
    const urnv8 = urn.serialize(uuidv8);

    const example_result = "2489e9ad-2ee2-8e00-8ec9-32d5f69181c0";
    try std.testing.expectStringStartsWith(&urnv8, example_result[0..19]);

    try std.testing.expectEqual(core.Version.custom, core.version(uuidv8));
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

    const test_data = [_]u8{ 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15 };
    const uuidv8 = new(&test_data);
    const urnv8 = urn.serialize(uuidv8);
    try std.testing.expectEqualStrings("00010203-0405-8607-8809-0a0b0c0d0e0f", &urnv8);
}
