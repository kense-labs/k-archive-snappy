# 列存压缩接口草案

建议导入名为 `archive_snappy`。以下为讨论用伪签名，未承诺 K ABI。

```text
unpack_chunk(src: const u8[:], max_out: i64, out: SnappyOut&) -> i64
pack_chunk(src: const u8[:], out: SnappyOut&) -> i64
validate_chunk(src: const u8[:], max_out: i64) -> i64
uncompressed_length(src: const u8[:], out_len: i64&) -> i64
max_compressed_length(source_len: i64) -> i64
snappy_diagnostic(rc: i64) -> const u8[:]
```

| 契约 | 含义 |
| --- | --- |
| 输入 | 归档输入与资源预算，首个夹具使用「为列存压缩构造最小有效归档输入与资源预算，调用 unpack_chunk。对照组覆盖空文件、嵌套目录与大块数据」 |
| 成功 | 返回数据块与元信息，可按[验收用例](ACCEPTANCE.md)复核 |
| 失败 | 保留错误分类和出错上下文。损坏数据或超过额度时停止 |
| 生命周期 | 调用方持有输入。跨调用保存的数据须显式复制或转移所有权 |
