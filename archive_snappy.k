namespace archive_snappy;

import std;
import .internal.archive_snappy_core;

struct SnappyOut {
    data: u8[..255] = "",
    size: i64       = 0,
}

inline fn snappy_diagnostic(rc: i64) -> const u8[:] {
    if rc == 0 { return "ok"; }
    if rc == 1 { return "invalid_varint"; }
    if rc == 2 { return "budget_exceeded"; }
    if rc == 3 { return "invalid_backref_offset"; }
    return "truncated_or_length_mismatch";
}

fn unpack_chunk(src: const u8[:], max_out: i64, out: SnappyOut&) -> i64 {
    out = SnappyOut { .. };
    var p: i64 = 0;
    let decl_len, ok_v = archive_snappy_core::read_varint(src, p);
    if !ok_v {
        return 1;
    }
    if decl_len > max_out || decl_len > 255 {
        return 2;
    }
    var dst: u8[>..] = [];
    while p < src.len {
        let tag = archive_snappy_core::_k_at(src[..], p) as i64;
        p += 1;
        let kind = tag & 3;
        if kind == 0 {
            let lcode = tag >> 2;
            if lcode >= 60 {
                return 4;
            }
            let lit_len = lcode + 1;
            if p + lit_len > src.len || dst.len + lit_len > decl_len {
                return 4;
            }
            for i in lit_len {
                dst.push(archive_snappy_core::_k_at(src[..], p + i));
            }
            p += lit_len;
        } else if kind == 1 {
            if p >= src.len {
                return 4;
            }
            let clen = ((tag >> 2) & 7) + 4;
            let offset = (((tag >> 5) & 7) << 8) | archive_snappy_core::_k_at(src[..], p);
            p += 1;
            if offset == 0 || offset > dst.len {
                return 3;
            }
            if dst.len + clen > decl_len {
                return 4;
            }
            for i in clen {
                let b = archive_snappy_core::_k_at(dst[..], dst.len - offset);
                dst.push(b);
            }
        } else {
            return 4;
        }
    }
    if dst.len != decl_len {
        return 4;
    }
    out = SnappyOut { data: dst[..], size: dst.len };
    return 0;
}
