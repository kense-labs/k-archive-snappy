import std;
import archive_snappy from "..";

fn law(index: i64, expected: bool, actual: bool, post: bool) {
    print(index, " ", if expected { 1 } else { 0 }, " ", if actual { 1 } else { 0 }, " ", if post { 1 } else { 0 });
}

fn main() {
    var idx: i64 = 0;
    for offset in 0..4 {
        for budget in 5..9 {
            for decl in 6..8 {
                // Literal "ab" (len 2) + copy1 len=4 (tag=0x01) at `offset` -> total produced = 6
                let buf: u8[6] = [decl as! u8, 4, 97, 98, 1, offset as! u8];
                let expected = decl == 6 && decl <= budget && offset >= 1 && offset <= 2;
                var out = archive_snappy::SnappyOut { .. };
                let rc = archive_snappy::unpack_chunk(buf, budget, out);
                let actual = rc == 0;
                let post = if expected {
                    out.size == 6 && (if offset == 1 { out.data[..] == "abbbbb" } else { out.data[..] == "ababab" })
                } else {
                    out.size == 0 && rc != 0
                };
                law(idx, expected, actual, post);
                idx += 1;
            }
        }
    }
}
