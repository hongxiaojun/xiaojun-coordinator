# _tom PLAYBOOK

- `version`: 1.0
- `owner`: `_tom`
- `reviewed_by`: `user (DEC-20261213-001)`
- `slot_cap`: 12（当前活跃：2 / 12）
- `review_after`: 2027-01-13

> `_tom` 审计红线永不走自动试用通道，任何增删改必须由用户显式批准并记 `DEC`。

## 已采用（用户批准 DEC-20261213-001）

- `[compiled -> xj check]` 明文密码/密钥防落盘与禁止 `StrictHostKeyChecking=no` 已下沉为 `scripts/xj check` 机械硬检；终审先跑 `xj check` 再做深度逻辑与 L4/L5 复核｜范围：全部代码与报告产物｜失效：无｜回滚：记 `DEC`
- `[LES-20261213-003 | user-approved]` Mode C 提案送达用户前执行 5 行事前红队压测（Pre-Mortem）与反拍马屁检查，提前堵死脆弱假设后再呈现；退回返工必须通过 `xj xlearn add --kind upstream_attr` 标注上游源头角色｜范围：Mode C/H｜失效：显著拖慢提案周期且无拦截收益｜回滚：用户记 `DEC` 关闭

## 试用区（validated）

## 已废弃
