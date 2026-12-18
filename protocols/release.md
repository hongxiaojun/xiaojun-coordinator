# 发布运维

`_ship` 只执行已经登记的发布入口。入口的命令、目标和排除对象写在对应技能或脚本里。本协议不再抄一份设备名单。

## 谁做什么

| 情况 | Owner |
|---|---|
| 跑一个已经登记的入口 | `_ship` |
| 入口还不存在，或要改命令、目标、签名方式 | `_dev` 先写失败测试再改；改动交 `_tom` |
| 固件、刷机、Bootloader | `_hw` |
| 产品行为、范围、验收标准 | `_pm` / `_lead`，不由 `_ship` 决定 |

没改入口的重复发布，不等 `_tom` 再跑。改了入口，先审计再交给 `_ship`。

## 登记

一条入口要有触发句、一条可复跑命令、目标，以及明确不覆盖的对象。

| 触发 | 技能 |
|---|---|
| 「lumi 安装重签」 | `~/.grok/skills/lumi-ios-resign/SKILL.md` |

## 执行

1. 只跑登记命令。不临时改参数，不手写编译或签名。入口要连设备时，先有一张通过 `protocols/network.md` 连通卡闸门的卡。
2. 不改产品源码，不改发布脚本，不 commit。
3. 一台失败不取消另一台，除非入口自己这样写。
4. 不拉起应用，除非入口写明。
5. 报告不写团队号、私钥、完整序列号。
6. 结果写入 `<repo>/.xiaojun/artifacts/release/REL-<task>.md`。
7. 纯执行时 `scope_check` 应为 `clean`。仓库里出现脚本或产品 diff，停下交回 `_xiaojun`。

## 7 天非付费账号机会窗口自动重签（`xj ship`）

针对非付费开发者账号 7 天（168h）签名过期问题，`_ship` 维护**逐台设备独立倒计时**与**机会窗口自动续签**（所有具体设备名、脚本路径、团队号仅保存在本机 gitignored `<repo>/.xiaojun/RESIGN_SCHEDULE.json` 与 `RESIGN_STATE.json`，绝不写入公开仓库）：

1. **初始化登记**：`xj --repo <repo> ship init --app <name> --cmd-template "<已登记命令 {device}>" --probe-script <探测脚本> --device <d1> --device <d2> ...`
2. **机会窗口巡检**（`scripts/xj-resign-watch.sh` + `launchd/com.xiaojun.coordinator-resign.plist`，每 2 小时轻量触发）：
   - 剩余寿命 **> 48h**：零开销直接跳过，不触发编译。
   - 进入续签窗口（剩余 **≤ 48h**）：先通过 `devicectl` + `probe_script` 探测单台设备是否 `ready`（休眠 tunnel 自动尝试轻量唤醒一次）；**就绪即单独重签该设备**，打印 `Installed` 后重置 168h 倒计时并生成脱敏 `REL-RESIGN-*.md`。
   - **离线容错**：未就绪记 `OFFLINE`（不退避，2 小时后继续机会探测）；剩余 **≤ 24h** 仍未就绪则弹系统桌面通知提醒解锁/连线（同类告警 6 小时内不重复轰炸）。
   - **失败退避防风控**：若编译或签名失败（如钥匙串锁定、工作区未编通），记 `BUILD_FAIL`/`SIGN_FAIL` 并自动进入 **6 小时退避** + 桌面告警，绝不卸载手机旧包。
3. **发版联动与统一看板（Option 3）**：自治维护工厂（`xj auto`）自动发完新版本且项目开启 `release_trigger: true` 时，自动触发 `xj-resign-watch.sh --on-release` 对在线设备无感升级并顺带刷新 7 天有效期；各设备剩余小时数统一汇总展示在 `xj auto status --all` 与 `xj ship status --all`。
