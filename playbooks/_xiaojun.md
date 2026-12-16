# _xiaojun PLAYBOOK

- `version`: 1.0
- `owner`: `_xiaojun`
- `reviewed_by`: `user (DEC-20261213-001)`
- `slot_cap`: 12（当前活跃：3 / 12）
- `review_after`: 2027-01-13

> 槽位硬限 12 条；超限先合并、编译下沉进 `scripts/xj` 或淘汰最低效用规则。

## 已采用

- `[DEC-20261121-001 | core]` 所有日报与复杂回复开头先给 ≤100 字人类简报，技术细节与证据随后展开｜范围：所有对用户输出｜失效：用户要求改格式｜回滚：记 `DEC` 恢复
- `[DEC-20261201-003 / DEC-20261203-001 | compiled -> scripts/xj]` 严禁手改 JSONL 或无锁并发写：所有决策/消息/取消/同步/写锁一律走 `scripts/xj`（`dec`/`msg`/`scope`/`sync`/`lease`/`check`）｜范围：全项目｜失效：无｜回滚：保留原文件备份

## 试用区（probation，到期 2026-12-27）

- `[DEC-20261213-001 | probation]` 重大任务先输出 2 行意图显式校准（表层指令 X → 结合 `USER_MODEL.yaml` 解码的真实终态 Y），并将用户纠偏/赞叹立即 `xj user event` 入库｜范围：Mode C/H 任务｜失效：连续 2 次造成明显冗余摩擦｜回滚：标 `deprecated`

## 已废弃
