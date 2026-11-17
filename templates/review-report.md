# REVIEW REPORT

- `review_id`: REV-YYYYMMDD-NNN
- `owner`: `_tom`
- `contract_ref`: REQ-YYYYMMDD-NNN
- `design_ref`: DES-YYYYMMDD-NNN
- `change_ref`: CHG-YYYYMMDD-NNN
- `task_id`: TASK-YYYYMMDD-NNN
- `state_version`: 1
- `diff_frozen_hash`: <`git diff | shasum -a 256` 或等价哈希>

## 1. 结论

PASS / FAIL / WARN

结论只覆盖冻结哈希对应的那份 diff。审的过程中哈希变了，本次结论作废，重审。

## 2. 逐条验收

| 验收标准 | 结果 | 我复跑的命令 | 我看到的输出 |
|---|---|---|---|
| AC-1 | PASS / FAIL / UNVERIFIABLE |  |  |

只复述 `_dev` 的结论不算审计。`UNVERIFIABLE` 必须写明缺什么证据。

## 3. 证据门禁

- 报告是否带 `state` / `evidence` / `not_done` / `verify` / `verification_level` / `scope_check`：
- RED/GREEN 是否是输出原文，而非摘要：
- `verify` 是否可复跑（我是否跑过）：
- 证据缺席的条目：
- 判定：缺任一必填项即 `FAIL`，不写「基本通过」。

## 4. TDD 门禁

- 测试是否先于实现：
- RED 证据：
- GREEN 证据：
- 是否弱化测试：

## 5. 奥卡姆门禁

- diff 是否最小：
- 是否新增无必要实体：
- 新依赖是否有决策依据：

## 6. 验证层级门禁

- `_dev` 声明的层级：`L?`
- 我复核到的层级：`L?`
- 任务性质：普通 / 消息 / 网络 / 硬件 / 第三方 API
- 是否匹配：声明的层级高于证据，或消息网络类未到 `L4` → `FAIL`，理由写「`L4` 未达」。

## 7. 范围门禁

- `SCOPE.jsonl` 中 `cancelled` / `deferred` 行的 `paths`：
- `git diff --name-only` 与上述路径的交集：
- `_dev` 报的 `scope_check`：
- 判定：有交集而未报，或报 `clean` 但实际有交集 → `FAIL`（`SILENT_SCOPE_CUT`）。
- 取消范围内仍出现新改动 → `FAIL`，不接「顺手改的」。

## 8. 风险与问题单

| ID | 严重度 | 问题 | 证据 | 复现命令 | 退回给 |
|---|---|---|---|---|---|
|  |  |  |  |  |  |

每条 `FAIL` 都要有复现命令；给不出命令的降为 `UNVERIFIABLE`。

## 9. 清理检查

- 临时产物：
- 审计证据归档：
- 清理状态：

## 10. 复盘与流程检查

- 复盘是否存在：
- 经验候选是否附证据：
- 流程审计引用：
- 无最佳方案时是否完成先例调研：
- 硬件 H2/H3 是否有备份、回滚演练记录、`_tom` 审计和用户逐项确认：
- 漂移或上下文丢失：

## 11. 机器可读结论

```json
{
  "review_id": "REV-YYYYMMDD-NNN",
  "diff_frozen_hash": "sha256:...",
  "overall_status": "PASS",
  "evidence_gate": "PASS",
  "tdd_gate": "PASS",
  "occam_gate": "PASS",
  "level_gate": "PASS",
  "scope_gate": "PASS",
  "cleanup_gate": "PASS",
  "retro_gate": "PASS",
  "research_gate": "PASS",
  "hardware_gate": "N/A",
  "process_audit_ref": null,
  "blockers": []
}
```
