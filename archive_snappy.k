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

inline fn max_compressed_length(source_len: i64) -> i64 {
    if source_len < 0 {
        return 0;
    }
    return 32 + source_len + (source_len / 6);
}

inline fn uncompressed_length(src: const u8[:], out_len: i64&) -> i64 {
    out_len = 0;
    var p: i64 = 0;
    let decl_len, ok_v = archive_snappy_core::read_varint(src, p);
    if !ok_v {
        return 1;
    }
    out_len = decl_len;
    return 0;
}

fn validate_chunk(src: const u8[:], max_out: i64) -> i64 {
    var p: i64 = 0;
    let decl_len, ok_v = archive_snappy_core::read_varint(src, p);
    if !ok_v {
        return 1;
    }
    if decl_len > max_out || decl_len > 255 {
        return 2;
    }
    var dlen: i64 = 0;
    let slen = src.len;
    while p < slen {
        let tag = src[p] as i64;
        p += 1;
        let kind = tag & 3;
        if kind == 0 {
            let lcode = tag >> 2;
            if lcode >= 60 {
                return 4;
            }
            let lit_len = lcode + 1;
            if p + lit_len > slen || dlen + lit_len > decl_len {
                return 4;
            }
            p += lit_len;
            dlen += lit_len;
        } else if kind == 1 {
            if p >= slen {
                return 4;
            }
            let clen = ((tag >> 2) & 7) + 4;
            let offset = (((tag >> 5) & 7) << 8) | src[p];
            p += 1;
            if offset == 0 || offset > dlen {
                return 3;
            }
            if dlen + clen > decl_len {
                return 4;
            }
            dlen += clen;
        } else {
            return 4;
        }
    }
    if dlen != decl_len {
        return 4;
    }
    return 0;
}

fn unpack_chunk(src: const u8[:], max_out: i64, out: SnappyOut&) -> i64 {
    out.size = 0;
    out.data = "";
    var p: i64 = 0;
    let decl_len, ok_v = archive_snappy_core::read_varint(src, p);
    if !ok_v {
        return 1;
    }
    if decl_len > max_out || decl_len > 255 {
        return 2;
    }
    var dst: u8[255] = [0; 255];
    var dlen: i64 = 0;
    let slen = src.len;
    while p < slen {
        let tag = src[p] as i64;
        p += 1;
        let kind = tag & 3;
        if kind == 0 {
            let lcode = tag >> 2;
            if lcode >= 60 {
                return 4;
            }
            let lit_len = lcode + 1;
            if p + lit_len > slen || dlen + lit_len > decl_len {
                return 4;
            }
            for i in lit_len {
                dst[dlen + i] = src[p + i];
            }
            dlen += lit_len;
            p += lit_len;
        } else if kind == 1 {
            if p >= slen {
                return 4;
            }
            let clen = ((tag >> 2) & 7) + 4;
            let offset = (((tag >> 5) & 7) << 8) | src[p];
            p += 1;
            if offset == 0 || offset > dlen {
                return 3;
            }
            if dlen + clen > decl_len {
                return 4;
            }
            for i in clen {
                dst[dlen + i] = dst[dlen + i - offset];
            }
            dlen += clen;
        } else {
            return 4;
        }
    }
    if dlen != decl_len {
        return 4;
    }
    out.data = dst[0..dlen];
    out.size = dlen;
    return 0;
}

fn pack_chunk(src: const u8[:], out: SnappyOut&) -> i64 {
    out.size = 0;
    out.data = "";
    let slen = src.len;
    if slen > 255 {
        return 2;
    }
    var dst: u8[255] = [0; 255];
    var dp: i64 = 0;
    if !archive_snappy_core::write_varint(slen, dst[..], dp) {
        return 2;
    }
    var ip: i64 = 0;
    var lit_start: i64 = 0;
    while ip < slen {
        var best_len: i64 = 0;
        var best_off: i64 = 0;
        if ip >= 1 && ip + 4 <= slen {
            let max_off = if ip < 2047 { ip } else { 2047 };
            var off: i64 = 1;
            while off <= max_off {
                if src[ip - off] == src[ip] &&
                   src[ip - off + 1] == src[ip + 1] &&
                   src[ip - off + 2] == src[ip + 2] &&
                   src[ip - off + 3] == src[ip + 3] {
                    var mlen: i64 = 4;
                    let lim = if slen - ip < 11 { slen - ip } else { 11 };
                    while mlen < lim && src[ip - off + mlen] == src[ip + mlen] {
                        mlen += 1;
                    }
                    if mlen > best_len {
                        best_len = mlen;
                        best_off = off;
                        if mlen == 11 {
                            break;
                        }
                    }
                }
                off += 1;
            }
        }
        if best_len >= 4 {
            // Flush pending literals in chunks of up to 60 bytes
            while lit_start < ip {
                let chunk_len = if ip - lit_start > 60 { 60 } else { ip - lit_start };
                if dp + 1 + chunk_len > 255 {
                    return 2;
                }
                dst[dp] = ((chunk_len - 1) << 2) as! u8;
                dp += 1;
                for j in chunk_len {
                    dst[dp + j] = src[lit_start + j];
                }
                dp += chunk_len;
                lit_start += chunk_len;
            }
            if dp + 2 > 255 {
                return 2;
            }
            let tag = 1 | ((best_len - 4) << 2) | (((best_off >> 8) & 7) << 5);
            dst[dp] = tag as! u8;
            dst[dp + 1] = (best_off & 0xff) as! u8;
            dp += 2;
            ip += best_len;
            lit_start = ip;
        } else {
            ip += 1;
        }
    }
    while lit_start < slen {
        let chunk_len = if slen - lit_start > 60 { 60 } else { slen - lit_start };
        if dp + 1 + chunk_len > 255 {
            return 2;
        }
        dst[dp] = ((chunk_len - 1) << 2) as! u8;
        dp += 1;
        for j in chunk_len {
            dst[dp + j] = src[lit_start + j];
        }
        dp += chunk_len;
        lit_start += chunk_len;
    }
    out.data = dst[0..dp];
    out.size = dp;
    return 0;
}
