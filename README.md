# 钉钉 Arch 版（deb 重打包，非官方）

把官方 deb 包解包，再重新打包成 Arch 系统能装的软件。

**先说清楚：这个包 bug 很多。** 目前能算稳定的只有两件事：

- **看直播**
- **发消息**

设置面板、部分 webview 页面、窗口缩放这些随时会出问题。下面列的坑都是实测踩过的，不是猜的。

## 基本信息

| 项 | 值 |
|---|---|
| 来源 | 官方 `com.alibabainc.dingtalk_9.0.0.261201001_amd64.deb` |
| 做法 | `dpkg -x` 解包 → 重排目录 → 打成本地 pacman 包 |
| 目标系统 | Arch Linux / glibc 2.44 / Wayland (XWayland) |
| 官方支持 | 无。钉钉官方只发 deb / rpm |

## 已知 bug（实测）

1. **启动直接崩（SIGILL）**：`Elevator.sh` 用 `ldd --version | grep ldd | cut -d' ' -f5` 取 glibc 版本，在 Arch 上取到空值，误判成老 glibc，预加载自带的 `envlib.so`，NSS 初始化失败（`NSS error code: -8023`），接着执行到非法指令。仓库里的 `files/Elevator.sh` 已改成 `getconf GNU_LIBC_VERSION`。
2. **设置面板错位 / 右侧白边 / 左侧透明栏**：CEF 里 `devicePixelRatio=1.5`、`innerWidth=480`，宿主按 1080 给尺寸，客户端却把 720 当物理像素写进 child bounds（`from=1080x1217 to=720x888`），CSS 与物理像素差 1.5 倍。启动参数强制 `--force-device-scale-factor=1` 能把布局拉回来。
3. **设置面板的 × 关不掉**：启动日志里 `AddMethod(), "closeFunctionalConvSettingPanel" allread exists.` 这类重复注册冲突有几百条，点 × 只打一条 `handled [sucessed]`，宿主根本不销毁面板。本仓库给了一个外部工具 `dingtalk-closepanel` 强行关。
4. **面板每次启动自己回来**：状态存在加密的 `~/.config/DingTalk/userdata/UserStorage` 里，删它会掉登录（聊天记录不丢）。

## 仓库内容

| 文件 | 作用 |
|---|---|
| `files/Elevator.sh` | 修好的启动器（libc 版本解析、强制 DPR=1、参数透传、启动日志） |
| `bin/dingtalk-log` | 看启动日志（`-f` 跟随 / `-l` 列表 / `-e` 只看错误 / `-c` 过滤噪音） |
| `bin/dingtalk-closepanel` | 面板卡住、× 关不掉时一键关掉 |
| `bin/dingtalk-reset-ui` | 清 UI 状态让面板不再自动弹（会掉登录，需重新扫码） |
| `docs/安装说明.md` | 从 deb 到 pacman 包的完整安装记录 |
| `docs/崩溃排障日志.md` | 逐条排障过程、日志证据、排除项对照表 |

## 安装

```sh
git clone https://github.com/houchenhan47-stack/dingtalk-arch.git
cd dingtalk-arch
sudo ./install.sh
```

`install.sh` 会先把原 `Elevator.sh` 备份成 `Elevator.sh.bak-<时间戳>`，出问题能还原。

## 用法

```sh
dingtalk-log          # 看最近一次启动日志
dingtalk-log -e       # 只看 ERROR/WARNING 和退出码
dingtalk-closepanel   # 设置面板卡住、关不掉时执行
dingtalk-reset-ui     # 面板每次启动都自己弹出来时用（会掉登录）
```

## 限制

- 钉钉升级后 `Elevator.sh` 会被包管理器覆盖，重跑 `install.sh`。
- 强制 DPR=1 后界面比 1.5 倍时小一圈，这是让 CSS 与物理像素 1:1 的代价。
- 只保证看直播、发消息；其它功能坏了要么自己修，要么等官方。

## 日志位置

`${XDG_STATE_HOME:-$HOME/.local/state}/dingtalk-launcher/`，保留最近 10 次启动，`latest.log` 指向最新一份，末尾记录退出码和信号解释。
