# TB321FU Lenovo OTA Guard

一个只做一件事的最小 KernelSU / SukiSU 模块：**在 Android 启动完成后，仅冻结 `com.lenovo.ota`（user 0），不修改 `/system`、hosts、DNS、防火墙、属性或启动镜像。**

v1.0 在 **TB321FU / ROW Android 17 / SukiSU Nova** 上完成过实机验收：安装并重启激活后，`com.lenovo.ota` 真实进入 `enabled=3`（disabled-user）；真实 `ksud module action` 暂停后 `enabled=1`、再次恢复保护后回到 `enabled=3`，最终保护激活。

## 已知范围

- 目标环境：TB321FU（Y700 三代）ROW Android 17 / SukiSU Nova；其它版本未验证，不要直接当作通用 OTA 模块。
- 唯一操作对象：`/system/priv-app/LenovoOTA` 对应的包 `com.lenovo.ota`。
- 本模块只做设备内的更新器冻结，不重复实现 hosts、防火墙或域名层。用户可另外在网络层封锁 OTA 域名作为纵深；模块不验证、不改动这些外部规则。
- 不保证能拦截系统里所有非 LenovoOTA 的升级路径，详细边界见下文。

## 行为

1. 模块启用后，`service.sh` 在 `sys.boot_completed=1` 后延迟 5 秒调用一次 `/system/bin/pm disable-user --user 0 com.lenovo.ota`。
2. 只有在本模块看到包当时处于启用状态、并发起停用时才写 `owned` 标记；如果更新器在安装前已经被你手动停用，暂停或卸载不会把它启用。
3. 安装/启用后不会轮询后台服务；每分钟守护会多耗唤醒，本模块不这么做。每个启动周期只执行一次，状态由 Android Package Manager 持久化。
4. SukiSU 管理器里的 ▶ Action 按钮用于切换：
   - 保护中 → 点一次：暂停保护，并只对自己停用的更新器执行 `pm enable --user 0 com.lenovo.ota`；
   - 已暂停 → 点一次：恢复保护，立即停用更新器（不用重启）。下一次启动也会按暂停/保护状态执行。
5. 状态与日志在 `/data/adb/tb321fu_ota_guard/`：
   - `paused`：存在表示用户主动暂停；
   - `owned`：模块拥有停用动作，可安全恢复；
   - `guard.log`：启动/切换/失败记录。

## 安装

从 [Releases](../../releases) 下载 `tb321fu_ota_guard-v1.0.zip` 并在 SukiSU/KernelSU 兼容管理器的 Module 页面安装，或：

```sh
adb push tb321fu_ota_guard-v1.0.zip /data/local/tmp/
adb shell su -c 'ksud module install /data/local/tmp/tb321fu_ota_guard-v1.0.zip'
```

安装后需要重启激活 `service.sh`；重启会中断当前使用，请先保存工作并做好救援准备。安装后验收：

```sh
adb shell 'pm list packages -d --user 0 | grep -x package:com.lenovo.ota'
adb shell 'dumpsys package com.lenovo.ota | grep -E "enabled=|stopped="'
adb shell su -c 'tail -n 20 /data/adb/tb321fu_ota_guard/guard.log'
adb shell 'dumpsys battery | grep -E "level:|status:"'
```

2026-12-30 在 TB321FU ROW17 上实测：安装时设备端 ZIP 哈希与本地一致；`ksud module install` 返回 0，普通重启后模块 `enabled=true update=false action=true web=false`。真实 Package Manager 状态为 `disabled-user`：`dumpsys` User 0 `enabled=3`，`pm list packages -d --user 0` 包含 `package:com.lenovo.ota`，`ps -A` 无该包进程。`ksud module action tb321fu_ota_guard` 真实暂停/恢复两次均返回 0，最终 `paused` 不存在、`owned` 存在。管理器 UI 的 ▶ 按钮走同一 `action.sh`，本次真实验收由 `ksud` CLI 调用，未通过界面点击。

## 手动恢复

```sh
adb shell su -c 'pm enable --user 0 com.lenovo.ota'
```

恢复后更新页/通知可能回来；若另有网络层封锁，由使用者自行保留或调整规则。

## 暂停、禁用或卸载

- **推荐顺序：先在模块 Action 点一次暂停并确认恢复成功，再在管理器里删除模块。** 这样更新器的启用状态已经还原。
- 只“禁用模块”不会自动还原：Android 里 `pm disable-user` 的结果已经持久化，脚本不再运行不会自动改回。要恢复就点 Action（模块启用时）或执行上面的手动恢复命令。
- 直接卸载由 KernelSU/SukiSU 调 `uninstall.sh`；它只在系统已启动完成且 `owned` 存在时尝试恢复。如果管理器在下一次启动早期执行该脚本，自动恢复可能被跳过，日志会记录，此时用上面的手动命令恢复即可。
- `uninstall.sh` 会清除上一次留下的 `paused` 开关，避免以后重装时一启动就处于暂停状态；推荐先点 Action 暂停并确认恢复成功再卸载。
- 手动恢复以后如果还想让模块继续保护，点 Action 或重启（不要同时在 paused 状态）。

## 风险与边界

- 代价是系统更新页/通知可能不可用或报错；这是冻结更新器的预期结果。不删 `/system` APK，不卸载，不影响 AVB、内核、启动槽或 Armada。
- 它是冻结，不是安全沙箱：如果别的系统组件未来接管升级，或者系统更新器被重新启用且模块被绕过，本模块无法保证阻止所有 OTA。仍然不要接受 OTA。
- 不要把它和“清 userdata / 刷机 / 回退”混用；恢复出厂或换系统后 `/data/adb` 状态和包启用状态会变化，需要重新检查和安装。
- 只处理 `com.lenovo.ota`；如果目标设备没有该包，会写日志并跳过，不会猜测或停用其它“update”包。
- 文件 `service.sh`、`action.sh`、`uninstall.sh` 由 root 运行；请只从可信来源安装。本模块没有 `system/`、`post-fs-data.sh` 或额外可执行文件，因此不依赖 metamodule。

## 构建

```powershell
python build.py
```

生成 `dist/tb321fu_ota_guard-v1.0.zip` 和对应 `.sha256`；ZIP 只包含 `module.prop`、`guard-lib.sh`、`service.sh`、`action.sh`、`uninstall.sh`。脚本与属性文件均要求 LF。

## 与 GitHub 现成方案的关系

调研时主要对比了以下公开项目；这是当时的检索结果，不构成对其它方案的一概否定：

- 未找到可直接安装且明确支持 TB321FU/ROW17 的现成 OTA 屏蔽模块。
- `manhgdev/Block-OTA-Update` 的 v7.3 自动规则只面向 Pixel，Lenovo 被归入 Motorola 分支且目标包不对；不能直接替代本模块。
- `juic3b0x/Motorola-OTA-Blocker-KernelSU` 只针对 Motorola `3c_ota` 路径。
- `ZTool-Project/ZUX-ZTool` 虽包含系统更新拦截功能，但它是需要 LSPosed 的 ZUXOS 大而全模块，作用域广且适配声明并非本机 ROW17/SukiSU 环境，不作为最小低风险方案。
- `LarrysGIT/Root_TB371FC` 的教程给出过 `pm disable com.lenovo.ota` 这一手动做法，但没有现成可安装模块。

本模块是把“只冻结更新器”这一原则做成可安装、可暂停/恢复、带所有权记录的 KernelSU/SukiSU 模块。

## License

MIT，见 `LICENSE`。
