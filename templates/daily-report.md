# DAILY-YYYYMMDD

## 0. 人类简报与元信息

> 简报：≤100 字，面向人的当日摘要（发生了什么 + 要不要用户定）。
> 写在最前面，用户每天扫这 100 字；后面的部分是给 AI 和对账用的。
> 简报里每句话必须有正文证据支撑，不写印象分。

<这里是 ≤100 字的人类简报>

### 元信息

| 项 | 值 |
|---|---|
| `daily_id` | DAILY-YYYYMMDD |
| `project_key` | <仓库目录名> |
| `date` | YYYY-MM-DD |
| `generated_at` | YYYY-MM-DD HH:MM |
| `mode` | on_time / late / backfill |
| `late_reason` | <on_time 时写 none> |
| `state_version` | 0 |
| `sample` | 信封 N 条 / 任务 M 个 |
| `owner` | `_watch`（数字来自 `_tom`） |

> 一页以内。每行必须有证据；没有证据的说法不进本文件。

## 1. 今天发生了什么

### 1.1 事实流水

| 时间 | 项目 | 事件 | 证据 |
|---|---|---|---|
| HH:MM |  |  | `.xiaojun/...` |

只写四类事件：任务状态变化、交接、审计结论、外部决策。
同类超过 5 条时合并一行给总数，细节留在原文件。

### 1.2 记账

数字逐格抄 `LEDGER.jsonl` 当日行，不改不估。

| 指标 | 数值 | 口径 |
|---|---:|---|
| 活跃任务 |  | `STATE.md` 当日变化的任务数 |
| 交接次数 |  | `MESSAGES.jsonl` 的 `HANDOFF` 信封数 |
| 退回返工 |  | `_tom` 退回 `_dev` 的次数 |
| 审计 PASS / FAIL / WARN | 0 / 0 / 0 | 当日 `REVIEW_REPORT` 最终 verdict |
| 对齐 A1 / A2 / A3 | 0 / 0 / 0 | `ALIGNMENT.jsonl` 当日行数 |
| 其中已处理 |  | 同日有处理记录的行数 |
| 决策入账 |  | `DECISIONS.jsonl` 当日新增 |
| 调研开启 |  | 当日新建 `RESEARCH-*.md` |
| 成本 | unknown | 拿不到就写 unknown，不估算 |
| 周期时间 |  | 当日关闭任务 ACTIVE→DONE 小时数 |

对账：与 `METRICS.jsonl` 逐项比对。不一致写 `MISMATCH: <字段> LEDGER=a METRICS=b`，
并在 §3 登记。

## 2. 沟通质量

### 2.1 通道

| 通道 | 代码 | 样本 | STOP | SLOW | NOISE | 判定 |
|---|---|---:|---:|---:|---:|---|
| 用户 ↔ `_xiaojun` | `U2C` |  |  |  |  |  |
| `_xiaojun` ↔ 专家 | `C2S` |  |  |  |  |  |
| 专家 ↔ 专家 | `S2S` |  |  |  |  |  |
| `_tom` ↔ `_dev` | `T2D` |  |  |  |  |  |
| `_mirror` ↔ 用户 | `M2U` |  |  |  |  |  |

总评（取最差通道）：`SMOOTH` / `FRICTION` / `BLOCKED` / `INSUFFICIENT`

### 2.2 缺陷

| 编号 | 代码 | 级别 | 通道 | 原句 | 证据 | 影响 | 修复方向 |
|---|---|---|---|---|---|---|---|
| 1 |  |  |  |  |  |  |  |

每条通道最多 3 条，其余写「另有 N 条同类」。原句必须逐字引用。

### 2.3 昨日闭合

| 昨日编号 | 代码 | 状态 | 依据 |
|---|---|---|---|
|  |  | FIXED / IMPROVING / OPEN / DROPPED |  |

闭合率：FIXED ÷ 昨日总数 = __%

## 3. 未闭合

| 类型 | 内容 | 证据 | 卡了几天 |
|---|---|---|---|
| FAIL 问题单 |  |  |  |
| A1–A3 未清零 |  |  |  |
| 沟通缺陷 |  |  |  |
| 账目 MISMATCH |  |  |  |
| 清理债 |  |  |  |
| 阻塞 |  |  |  |

只列真的还开着的。已闭合的移出本表，不写「已解决」占位。

## 4. 明日

- 第一件事（只一条）：
- 需要用户定（≤ 3 条，每条一句话，标注不定会怎样）：
  1.

```json
{
  "daily_id": "DAILY-YYYYMMDD",
  "project_key": "",
  "date": "YYYY-MM-DD",
  "generated_at": "YYYY-MM-DDTHH:MM:SS",
  "mode": "on_time",
  "late_reason": null,
  "covers_date": "YYYY-MM-DD",
  "state_version": 0,
  "sample": { "envelopes": 0, "tasks": 0 },
  "ledger_synced": true,
  "channels": [
    { "code": "U2C", "sample": 0, "stop": 0, "slow": 0, "noise": 0, "verdict": "INSUFFICIENT" },
    { "code": "C2S", "sample": 0, "stop": 0, "slow": 0, "noise": 0, "verdict": "INSUFFICIENT" },
    { "code": "S2S", "sample": 0, "stop": 0, "slow": 0, "noise": 0, "verdict": "INSUFFICIENT" },
    { "code": "T2D", "sample": 0, "stop": 0, "slow": 0, "noise": 0, "verdict": "INSUFFICIENT" },
    { "code": "M2U", "sample": 0, "stop": 0, "slow": 0, "noise": 0, "verdict": "INSUFFICIENT" }
  ],
  "overall": "INSUFFICIENT",
  "defects": [],
  "closed_rate": 0,
  "open_items": 0,
  "needs_user_decision": 0,
  "first_action_tomorrow": "",
  "anomalies": []
}
```
