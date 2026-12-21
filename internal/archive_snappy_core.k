namespace archive_snappy_core;

import std;

inline fn _k_at(b: const u8[:], i: i64) -> u8 {
    return if i >= 0 && i < b.len { b[i] } else { 0 };
}
inline fn read_varint(buf: const u8[:], p: i64&) -> i64, bool {
    var val:   i64 = 0;
    var shift: i64 = 0;
    while p < buf.len && shift < 28 {
        let b = buf[p] as i64;
        p += 1;
        val |= (b & 0x7f) << shift;
        if (b & 0x80) == 0 {
            return val, true;
        }
        shift += 7;
    }
    return 0, false;
}

inline fn write_varint(v: i64, buf: u8[:], p: i64&) -> bool {
    var n = v;
    while true {
        if p >= buf.len {
            return false;
        }
        if n < 0x80 {
            buf[p] = n as! u8;
            p += 1;
            return true;
        }
        buf[p] = ((n & 0x7f) | 0x80) as! u8;
        p += 1;
        n >>= 7;
    }
    return false;
}
