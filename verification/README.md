# 有限域契约验证

- 实现提交 `b340c8d887f0f566e31ad2bfd0b590dbbb152aa6`，工具 `k v0.8.5 (runtime 05df1a2ae2ee)`
- [端到端程序](../tests/e2e.k) 通过。验证范围为真实 Snappy 块解压器，支持 varint 声明长度、字面量块 (tag 00) 与 1/2 字节回指复制 (tag 01/10，含重叠 RLE)，拒绝越界回指与超额解压。
- [独立判据及枚举](model.k) 生成 33 个观察值，期望为真的有 7 个，为假的有 26 个。
- 输入边界为覆盖字面量、重叠回指复制、零偏移/越界偏移、声明长度不符与预算超限共 32 组样本。
- 契约文件 SHA-256 为 `4ccf882fb958efdbb04688185788e0a2efffff4c8969f4d0905f6de04d38285b`。

## 结果

```text
states: 65 generated, 33 distinct, 0 left on queue, depth 2
actions (times enabled): Done=32 Evaluate=32
VERDICT: PASS
states: 67 generated, 34 distinct, 0 left on queue, depth 2
actions (times enabled): Done=33 Evaluate=33
VERDICT: PASS
```

TLC 穷举前 N−1 和全部 N 个观察值。每个编号由 K 测试程序的循环确定。每行包含编号、独立预期、实际判定与后置条件。模型校验判定相符且后置条件成立。检查对象是实际 K 代码在有限域内的结果表，不覆盖未枚举输入、真实并发交错、编译器正确性或外部服务行为。

## 反例

在临时副本把 `        return 1;
    }
    if decl_len > max_out || decl_len > 255 {
        return 2;
    }
    var dst: u8[255] = [0; 255];` 改为 `        return 1;
    }
    if decl_len > max_out + 64 || decl_len > 255 {
        return 2;
    }
    var dst: u8[255] = [0; 255];` 后，第 8 号观察值出现反例。预期 0，实际 1，后置条件 0。模型中反转 Observed 判断也触发 ContractHolds 违规。原始源码未被更改。

## 复核

运行 `k run tests/e2e.k` 和 `k run verification/model.k`。正式复核使用 kense 主仓库的 [验证脚本](https://github.com/kense-labs/kense/blob/main/ecosystem/verify.py) 和 dmoka/skills 的 model-check-design 工具。
