const std = @import("std");
const uuid = @import("uuid-zig");

pub fn main(init: std.process.Init) !void {
    // Uuid version 8 provides a way to create your own custom uuid.
    // Create a new UUID using a u128.
    const id1 = uuid.v8.new(789_145_870_123);
    // Create a new UUID using a 16 byte array
    var data: [16]u8 = @splat(0x4f);
    data[0] = 3;
    data[1] = 0xf0;
    const id2 = try uuid.v8.newBytes(&data);
    // Create a new UUID like v5 but with a different hashing function
    const namespace = try uuid.urn.deserialize("c1df9566-ad1e-4c5c-a4e2-a47d49ea3687");
    const Sha512 = std.crypto.hash.sha3.Sha3_512;
    const id3 = uuid.v8.newNameBased(Sha512, namespace, "some data here", .{});

    // The generated UUIDs are just two `u128`s. To translate
    // them into a human readable URNs, we use the serialize
    // function.
    const urn1 = uuid.urn.serialize(id1);
    const urn2 = uuid.urn.serialize(id2);
    const urn3 = uuid.urn.serialize(id3);

    // The data used to generate the id can be retreived again.
    // You can retrieve the data as bytes, even if the id was made with a u122
    const data1 = uuid.v8.getCustomBytes(id1);
    const data2 = uuid.v8.getCustomBytes(id2);
    // Some of the originil bits in the hash has been clobbered,
    // so there is no point to retreiving it, but you can if you really want to.
    const data3 = uuid.v8.getCustomBytes(id3);
    const namespace_urn = uuid.urn.serialize(namespace);

    // We write the new UUID to stdout.
    var stdout_buffer: [1024]u8 = undefined;
    var stdout_writer = std.Io.File.stdout().writer(init.io, &stdout_buffer);
    const stdout = &stdout_writer.interface;

    try stdout.print("v8: {s}\n\tdata: {x}\n", .{ urn1, data1 });
    try stdout.print("v8: {s}\n\tdata: {x}\n", .{ urn2, data2 });
    try stdout.print("v8: {s}\n\tnamespace: {s}\n\tdata: {x}\n", .{ urn3, namespace_urn, data3 });

    try stdout.flush();
}
