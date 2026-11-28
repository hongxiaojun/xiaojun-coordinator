# 范围取消协议

用户说「这个不做」「取消」「先放一放」时，用这里的机制，不靠口头转达。
范围账本：`<repo>/.xiaojun/SCOPE.jsonl`，字段见 `schemas/scope.schema.json`。

## 1. 谁能取消

- 只有用户能取消一个已经存在的范围。
- `_pm` 可以提出取消建议，但必须等用户确认后才写入账本。
- `_lead`、`_dev`、`_hw`、`_ship` 不得自行判断「这个不做也行」。自行缩范围记
  `SILENT_SCOPE_CUT`，`_tom` 直接 FAIL。

## 2. 账本只增不改

一次取消 = 追加一行，`status: cancelled`，旧行不动，历史可查。
改主意重新启用 = 再追加一行 `status: active`，并用 `supersedes` 指回被取代的 `scope_id`。

必填：`scope_id`、`status`、`kind`、`user_quote`、`dec_ref`、`contract_version`、
`paths`、`affected`、`disposition`、`effective_at`、`state_version`。

`kind` 取 `feature` / `ac` / `path` / `branch` / `task`。`paths` 用来给机器求交，
写文件或目录相对路径，不写描述。

## 3. 三步传播

1. **冻结**：`_pm` 追加账本行，`_xiaojun` 把 `state_version + 1`，旧 Context Packet 全部失效。
   从这一刻起，该范围内的一切写入停手。
2. **广播**：`_xiaojun` 给 `affected` 每人发 `CANCEL`，`requires_ack: true`，带 `scope_id`。
3. **逐人 ACK**：ACK 必须说明「我手上该范围内有没有在途工作」，以及处置
   `stop`（已提交且仍有价值，保留并说明理由）或 `revert`（未提交或半成品，回滚并给命令与结果）。
   不 ACK 的人视为仍在工作，不得宣布取消完成。

## 4. 冻结期间允许与禁止

允许：读、写账本、回滚、删除自己范围内的半成品、说明情况。

禁止：写该范围的代码、配置、文档、测试；新建分支；合并；发版；在别的任务里顺手改。

## 5. 取消自己的完成定义

取消不是一句话，它也要走到 `ACCEPTED`。六项齐了才算：

1. `SCOPE.jsonl` 有对应行，`user_quote` 是用户原句，不是转述。
2. `state_version` 已升，旧 Context Packet 全部标记失效。
3. 受影响成员全部有效 ACK，处置不是 `stop` 就是 `revert`。
4. 半成品、分支、开关、死代码已删，或登记为清理债务并写明负责人。
5. `_tom` 复检通过：`git diff --name-only` 与 `paths` 的交集为空，或交点已解释并记录 `DEC`。
6. `STATE.md`、契约 `version`、契约 `non_goals` 已同步。

## 6. 机械闸：scope_check

`_dev`、`_hw` 每次 `HANDOFF` 必须附 `scope_check` 一段。用脚本求交，不手抄：

```bash
~/xiaojun-coordinator/scripts/scope-check.sh            # 工作区改动
~/xiaojun-coordinator/scripts/scope-check.sh --base origin/main   # 连已提交的也算
~/xiaojun-coordinator/scripts/scope-check.sh --json     # 机器可读
```

- 退出码 `0` = `clean` 或 `no_ledger`；`1` = `hit`；`2` = 用法或数据错误（缺 git、
  账本行不合法、ref 不存在），按 `NOT_VERIFIED` 处理，不得当通过。
- `hit` 时必须逐条写明「为什么仍在改」并拿到 `DEC`，否则 `_tom` 判 FAIL。
- 默认 `--base HEAD` 只算未提交改动。凡已提交过的改动，审计时用
  `--base <取消前的 commit>` 或 `--base origin/main`，否则闸门看不见。
- 从未取消过任何东西、没有 `SCOPE.jsonl` 时输出 `no_ledger`，不算缺失。

匹配口径：`src/foo/` 是目录前缀；`src/*.py` 的 `*` 不跨目录，`**` 跨目录，`?` 单字符；
`src/foo.py` 精确匹配文件。`supersedes` 指回的旧行自动失效（重新启用后不再算冻结）。

## 7. 观测点

- `_watch`：用户说了取消，后续仍按旧范围推进且无 `CANCEL` / `DEC` → `C8 SILENT_SCOPE_CUT`。
- `_mirror`：用户原句的取消被复述成「暂缓」、缩小成部分取消或直接消失 → `A2 REQUIREMENT_DROP`。
- `_tom`：审计时发现被取消范围仍有改动 → FAIL，并在 `blockers` 里带 `scope_id`。
