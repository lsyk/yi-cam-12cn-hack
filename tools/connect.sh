#!/bin/bash
# 一键 telnet 进 yi cam
# 用法:
#   CAM_IP=192.168.1.20 ./tools/connect.sh
#   ./tools/connect.sh 192.168.1.20

CAM_IP="${1:-${CAM_IP:-}}"
if [ -z "$CAM_IP" ]; then
    echo "用法: CAM_IP=<摄像头IP> $0   或   $0 <摄像头IP>"
    exit 1
fi

if ! command -v telnet >/dev/null 2>&1; then
    echo "telnet 未安装(macOS 自 High Sierra 起移除)。用 nc 兜底:"
    echo "  brew install telnet  也行"
    exec nc "$CAM_IP" 23
fi

exec telnet "$CAM_IP"
