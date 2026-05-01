#!/bin/bash
# 抓一张 jpg 快照(主码流 / 子码流)
# 用法:
#   CAM_IP=192.168.1.20 ./tools/snapshot.sh                  # 主码流 → /tmp/yi-snap.jpg
#   CAM_IP=192.168.1.20 ./tools/snapshot.sh sub              # 子码流
#   CAM_IP=192.168.1.20 ./tools/snapshot.sh main /tmp/x.jpg

set -euo pipefail

CAM_IP="${CAM_IP:-}"
if [ -z "$CAM_IP" ]; then
    echo "用法: CAM_IP=<摄像头IP> $0 [main|sub] [输出路径]"
    exit 1
fi

WHICH="${1:-main}"
OUT="${2:-/tmp/yi-snap.jpg}"

case "$WHICH" in
    main) URL="rtsp://$CAM_IP:554/ch0_0.h264" ;;
    sub)  URL="rtsp://$CAM_IP:554/ch0_1.h264" ;;
    *) echo "用法: $0 [main|sub] [输出路径]"; exit 1 ;;
esac

if ! command -v ffmpeg >/dev/null 2>&1; then
    echo "需要 ffmpeg: brew install ffmpeg"
    exit 1
fi

ffmpeg -loglevel error -y -rtsp_transport tcp -i "$URL" -frames:v 1 -q:v 2 "$OUT"
echo "✓ saved → $OUT"
ls -la "$OUT"
