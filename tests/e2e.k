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
    print("E2E OK");
}
