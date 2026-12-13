# DingTalk on Arch Linux — 修复补丁

钉钉 Linux 版（`9.0.0-Release.261201001`，deb 包）在 Arch / glibc 2.44 上的两个硬故障，以及对应的本地修复。**不改官方二进制**，全部通过启动器脚本与外部工具解决。

## 症状与根因

### 1. 启动即崩（SIGILL / 非法指令）

`Elevator.sh` 用 `ldd --version | grep ldd | cut -d' ' -f5` 解析 glibc 版本。Arch 上 `ldd --version` 第一行是 `ldd (GNU libc) 2.44`，`-f5` 取到空值 → 版本比较走「老 glibc」分支 → 预加载自带的 `envlib.so` → NSS 初始化失败（`nss_util.cc(239) NSS error code: -8023`）→ 随后执行到非法指令。

修法：改用 `getconf GNU_LIBC_VERSION` 取版本，2.44 不再命中老分支。

### 2. 设置面板错位、白边、点 × 关不掉

- 页面 `devicePixelRatio` 是 1.5、`innerWidth` 只有 480（= 720 物理），但宿主按 1080 给尺寸，客户端把 720 当物理像素写进 `linux_cef_child_size_sync.h ... child bounds corrected from=1080x1217 to=720x888` → CSS 与物理像素差 1.5 倍，右侧大片空白 + 左侧透明栏。修法：启动参数强制 `--force-device-scale-factor=1`。
- `×` 点击无效：启动日志有 **438 条** `AddMethod(), "closeFunctionalConvSettingPanel" allread exists.` 这类 JSAPI 重复注册冲突，关闭入口没挂上，原生永远收不到关闭请求。这一条是钉钉客户端自身缺陷，本项目提供一个外部关面板工具绕开。

## 包含什么

| 文件 | 作用 |
|---|---|
| `files/Elevator.sh` | 修好的启动器：libc 解析修复、强制 DPR=1、参数透传 `"$@"`、启动日志 |
| `bin/dingtalk-log` | 看钉钉启动日志（`-f` 跟随 / `-l` 列表 / `-e` 只看错误 / `-c` 过滤噪音） |
| `bin/dingtalk-closepanel` | 面板卡住时一键关掉（走 devtools 协议） |
| `bin/dingtalk-reset-ui` | 清 UI 状态让面板不再自动弹（会掉登录，需重新扫码） |
| `docs/崩溃排障日志.md` | 完整排障过程、日志证据、排除项对照表 |
| `docs/安装说明.md` | 从 deb 包到 pacman 包的安装记录 |

## 安装

```sh
git clone https://github.com/houchenhan47-stack/dingtalk-arch.git
cd dingtalk-arch
sudo ./install.sh
```

`install.sh` 会先把原 `Elevator.sh` 备份成 `Elevator.sh.bak-<时间戳>`。

手动安装等价于：

```sh
sudo cp files/Elevator.sh /opt/apps/com.alibabainc.dingtalk/files/Elevator.sh
sudo chmod 755 /opt/apps/com.alibabainc.dingtalk/files/Elevator.sh
sudo install -m755 bin/dingtalk-log bin/dingtalk-closepanel bin/dingtalk-reset-ui /usr/local/bin/
```

## 用法

```sh
dingtalk-log          # 看最近一次启动日志
dingtalk-log -e       # 只看 ERROR/WARNING 和退出码
dingtalk-closepanel   # 设置面板卡住、关不掉时执行
dingtalk-reset-ui     # 面板每次启动都自己弹出来时用（会掉登录）
```

## 已知限制

- 面板的 `×` 本身仍然无效（钉钉 handler 缺陷），只能用 `dingtalk-closepanel` 关。
- 强制 DPR=1 后界面整体比 1.5 倍时更小，这是让 CSS 与物理像素 1:1 的代价。
- 钉钉升级后 `Elevator.sh` 会被包管理器覆盖，重跑 `install.sh` 即可。
- 只在 Arch + glibc 2.44 + Wayland/XWayland 验证过。

## 日志位置

`${XDG_STATE_HOME:-$HOME/.local/state}/dingtalk-launcher/`
保留最近 10 次启动，`latest.log` 指向最新一份，末尾记录退出码与信号解释。
