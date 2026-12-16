# _dev PLAYBOOK

- `version`: 1.0
- `owner`: `_dev`
- `reviewed_by`: `user (DEC-20261213-001)`
- `slot_cap`: 12（当前活跃：3 / 12）
- `review_after`: 2027-01-13

> 仅收录通用可移植的已验证规则（A 轨 `active` / 已编译）或 14 天试用规则（B 轨 `probation`）。私有环境经验仅存于本机 `.gitignore` 的 `memory/LESSONS.jsonl`。

## 已采用（A 轨实证 / 已编译）

- `[LES-20261120-001 / LES-20261203-003 | compiled -> xj check]` macOS bash 3.2 下变量紧跟中文/全角字符必须写 `${var}`（已编译进 `xj check` `BASH32_CJK_VAR` 机械拦截）；`rsync` 参数走数组 `"${cmd[@]}"`，`set -u` 空数组用 `"${arr[@]+...}"`｜范围：macOS `/bin/bash` 3.2｜失效：升级 bash ≥ 4.4｜回滚：标 `deprecated`
- `[LES-20261203-002 | active]` 部分嵌入式 nginx 在请求缺 `Accept-Encoding: gzip` 时对静态资源直接返回 404，抓取或逆向调试先对齐浏览器请求头｜范围：嵌入式 Web 调试｜失效：标准 nginx｜回滚：纯知识无需回滚
- `[LES-20261213-001 | active]` macOS 系统 `/usr/bin/python3` 为 3.9，脚本中使用 `X | Y` 类型标注必须在文件头加 `from __future__ import annotations`｜范围：零依赖本机 Python 脚本｜失效：全机升级 Python ≥ 3.10｜回滚：标 `deprecated`

## 试用区（probation，14 天自动考核）

## 已废弃
