#!/bin/bash
# 远程跟 yi cam 上的 hack.log(用 nc + 摄像头侧 tail -f)
# Ctrl+C 退出
#
# 用法: CAM_IP=192.168.1.20 ./tools/tail-log.sh

set -euo pipefail

CAM_IP="${CAM_IP:-}"
if [ -z "$CAM_IP" ]; then
    echo "用法: CAM_IP=<摄像头IP> $0"
    exit 1
fi

# busybox tail -f 走一个长连接,nc 拉通就行
exec sh -c "
    printf 'tail -f /home/hd1/test/hack.log\n'
    cat
" | nc "$CAM_IP" 23
