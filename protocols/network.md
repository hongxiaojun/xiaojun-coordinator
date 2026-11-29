# 连通卡门禁

家庭网络的当前地址和在线状态只有一张卡。记忆、`inventory.yaml`、技能默认值和聊天记录里的 IP 都是历史观察，不能拿来连接，也不能写进派发上下文当作当前地址。

用户已于 2026-11-28 把本规则定为硬门禁，决策 `DEC-20261128-001`。

## 何时必须打卡

任务会使用或核对这些东西里的任何一个，派发前先打卡：

- 局域网地址、Tailscale 地址、端口
- NAS、路由器、网关、DHCP、手机、电脑或其他设备的当前连通
- SSH、HTTP、ADB、安装、刷入，或任何要对设备发起的连接

只读公开文档、不连接家里设备的调研，不打卡。不碰地址和端口的代码任务，不打卡。

用户口头给的地址也要先出现在卡上。卡上没有，或显示不通，就停。

## 卡放哪

全屋只有这一处，不按产品仓库各存一份：

`/Users/xiaojun/xiaojun-coordinator/.xiaojun/artifacts/net/`

- `SNAP-YYYYMMDD-HHMMSS.json`：一次探测，只增不改
- `LATEST`：指向最新一张卡的文件名

卡上的 `host` 是打卡机器的 `ComputerName`。15 分钟内、同一台机器、已经覆盖本次全部目标的卡可以复用。过期、换了机器、或少了目标，就重新打。

## 命令

打卡，只探测点名的地址，不扫网段：

```text
~/xiaojun-coordinator/scripts/net-snap.sh --target 10.10.10.8:8000
```

检查。退出码 0 才许派发和连接，1 是阻断，2 是卡损坏或用法错误：

```text
~/xiaojun-coordinator/scripts/net-gate.sh --card <SNAP.json> --target 10.10.10.8:8000
```

只写地址时，要求 ping 为 `up`。写成 `地址:端口` 时，要求这个 TCP 端口为 `open`。一次可重复 `--target`。

## 谁做什么

| 角色 | 动作 |
|---|---|
| `_xiaojun` | 派发前打卡。把卡路径、时间和本次目标放进 Context Packet 的 `evidence_refs` 与 `constraints`。闸门不是 0 就不派连接动作，记 `BLOCKER` |
| `_hw` `_dev` `_lead` `_ship` | 动手前用自己的目标再跑一遍 `net-gate.sh`。没有通过的卡就 `CLARIFY` 并停止，不改用记得的地址 |
| `_tom` | 连接类证据对不上一张通过的卡，判 `FAIL` |

身份（角色、型号、怎么认出这台设备）仍看 `Documents/homelab-diagram/inventory.yaml` 和记忆。当前该连哪个地址，只看卡。

## 阻断时

- 不换一个旧地址再试
- 不把「上次是这个 IP」写进方案或命令
- 卡可以刷新一次。刷新后仍不通，就停，把卡路径交给用户
