#!/bin/sh
# DingTalk on Arch Linux — 修复补丁安装脚本
set -e

DT_DIR=/opt/apps/com.alibabainc.dingtalk/files
SRC_DIR=$(cd "$(dirname "$0")" && pwd)

if [ "$(id -u)" -ne 0 ]; then
    echo "需要 root：sudo $0" >&2
    exit 1
fi

if [ ! -d "$DT_DIR" ]; then
    echo "找不到钉钉目录 $DT_DIR，先安装钉钉。" >&2
    exit 1
fi

STAMP=$(date +%Y%m%d-%H%M%S)

if [ -f "$DT_DIR/Elevator.sh" ]; then
    cp -a "$DT_DIR/Elevator.sh" "$DT_DIR/Elevator.sh.bak-$STAMP"
    echo "已备份原启动器 -> $DT_DIR/Elevator.sh.bak-$STAMP"
fi

install -m755 "$SRC_DIR/files/Elevator.sh" "$DT_DIR/Elevator.sh"
install -m755 "$SRC_DIR/bin/dingtalk-log" /usr/local/bin/dingtalk-log
install -m755 "$SRC_DIR/bin/dingtalk-closepanel" /usr/local/bin/dingtalk-closepanel
install -m755 "$SRC_DIR/bin/dingtalk-reset-ui" /usr/local/bin/dingtalk-reset-ui

echo
echo "安装完成。"
echo "  启动钉钉：Elevator.sh 会自动带 --force-device-scale-factor=1 --remote-debugging-port=9222"
echo "  看日志：  dingtalk-log -e"
echo "  面板卡住：dingtalk-closepanel"
echo
echo "回滚：cp -a $DT_DIR/Elevator.sh.bak-$STAMP $DT_DIR/Elevator.sh"
