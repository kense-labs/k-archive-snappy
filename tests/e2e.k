import std;
import archive_snappy from "..";

fn main() {
    var out = archive_snappy::SnappyOut { .. };
    // Uncompressed len=7: literal "ab" (tag=(1<<2)|0=4, 'a', 'b') + copy1 len=5 ((1<<2)|1=5), offset=2 -> "abababa"
    let chunk: u8[6] = [7, 4, 97, 98, 5, 2];
    assert(archive_snappy::unpack_chunk(chunk, 32, out) == 0);
    assert(out.size == 7 && out.data[..] == "abababa");

    // Invalid back-reference offset=9 (> dst.len=2) rejected
    let bad_off: u8[6] = [7, 4, 97, 98, 5, 9];
    let rc_o = archive_snappy::unpack_chunk(bad_off, 32, out);
    assert(rc_o == 3 && archive_snappy::snappy_diagnostic(rc_o) == "invalid_backref_offset" && out.size == 0);

    // Budget cap rejected
    assert(archive_snappy::unpack_chunk(chunk, 4, out) == 2);

    // Invalid varint, extended literal, truncated literal/copy, copy overflow, unsupported kind, length mismatch & diagnostic
    let bad_v: u8[1] = [0x80];
    assert(archive_snappy::unpack_chunk(bad_v, 32, out) == 1);
    let ext_lit: u8[2] = [1, 0xf0];
    assert(archive_snappy::unpack_chunk(ext_lit, 32, out) == 4);
    let tr_lit: u8[3] = [5, 4, 97];
    assert(archive_snappy::unpack_chunk(tr_lit, 32, out) == 4);
    let tr_cp: u8[2] = [5, 1];
    assert(archive_snappy::unpack_chunk(tr_cp, 32, out) == 4);
    let ov_cp: u8[5] = [3, 0, 97, 5, 1];
    assert(archive_snappy::unpack_chunk(ov_cp, 32, out) == 4);
    let bad_k: u8[2] = [5, 2];
    assert(archive_snappy::unpack_chunk(bad_k, 32, out) == 4);
    let short_out: u8[3] = [5, 0, 97];
    assert(archive_snappy::unpack_chunk(short_out, 32, out) == 4);
    assert(archive_snappy::snappy_diagnostic(4) == "truncated_or_length_mismatch");

    // uncompressed_length, validate_chunk, max_compressed_length, pack_chunk round-trip
    var ulen: i64 = 0;
    assert(archive_snappy::uncompressed_length(chunk, ulen) == 0 && ulen == 7);
    assert(archive_snappy::uncompressed_length(bad_v, ulen) == 1 && ulen == 0);
    assert(archive_snappy::validate_chunk(chunk, 32) == 0);
    assert(archive_snappy::validate_chunk(bad_off, 32) == 3);
    assert(archive_snappy::validate_chunk(chunk, 4) == 2);
    assert(archive_snappy::max_compressed_length(12) == 46);
    assert(archive_snappy::max_compressed_length(-1) == 0);

    var packed = archive_snappy::SnappyOut { .. };
    let plain = "abababababababab";
    assert(archive_snappy::pack_chunk(plain, packed) == 0);
    assert(packed.size > 0 && packed.size < plain.len);
    assert(archive_snappy::validate_chunk(packed.data[..], 32) == 0);
    assert(archive_snappy::unpack_chunk(packed.data[..], 32, out) == 0);
    assert(out.size == plain.len && out.data[..] == plain);

    // Empty round-trip
    assert(archive_snappy::pack_chunk("", packed) == 0 && packed.size == 1);
    assert(archive_snappy::unpack_chunk(packed.data[..], 32, out) == 0 && out.size == 0);
    print("E2E OK");
}
