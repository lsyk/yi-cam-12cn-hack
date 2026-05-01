#!/bin/bash
# 把 sd/ 目录同步到挂载好的 SD 卡(macOS 默认 /Volumes/NO NAME)
# 用法:
#   ./tools/deploy.sh                          # 默认目标 /Volumes/NO\ NAME
#   ./tools/deploy.sh /Volumes/UNTITLED        # 自定义目标
#
# 第一次运行前请先复制并编辑配置:
#   cp sd/yi-hack.cfg.example sd/yi-hack.cfg

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SRC_DIR="$SCRIPT_DIR/../sd"
DEST="${1:-/Volumes/NO NAME}"

if [ ! -d "$DEST" ]; then
    echo "目标不存在: $DEST"
    echo "请先把 SD 卡挂上,或传入正确路径"
    exit 1
fi

if [ ! -f "$SRC_DIR/yi-hack.cfg" ]; then
    echo "缺少 sd/yi-hack.cfg。请先:"
    echo "  cp $SRC_DIR/yi-hack.cfg.example $SRC_DIR/yi-hack.cfg"
    echo "  按需编辑后再运行 deploy.sh"
    exit 1
fi

if [ ! -f "$SRC_DIR/rtspsvrM" ]; then
    echo "缺少 sd/rtspsvrM 二进制。从 fritz-smh/yi-hack 仓库取:"
    echo "  curl -fsSLo $SRC_DIR/rtspsvrM \\"
    echo "    https://raw.githubusercontent.com/fritz-smh/yi-hack/master/sd/test/rtspsvrM"
    exit 1
fi

mkdir -p "$DEST/test"

# 拷贝
cp -v "$SRC_DIR/equip_test.sh" "$DEST/test/equip_test.sh"
cp -v "$SRC_DIR/yi-hack.cfg"   "$DEST/test/yi-hack.cfg"
cp -v "$SRC_DIR/rtspsvrM"      "$DEST/test/rtspsvrM"

# 清掉旧的执行痕迹和 macOS 元数据
rm -f "$DEST/test/equip_test.sh.done" "$DEST/test/probe.log"
find "$DEST" -name '._*' -delete 2>/dev/null || true
find "$DEST" -name '.DS_Store' -delete 2>/dev/null || true

# 校验:必须是 LF 换行的 POSIX shell
file "$DEST/test/equip_test.sh"

echo ""
echo "✓ deploy 完成 → $DEST/test/"
echo ""
echo "下一步:"
echo "  1. diskutil eject \"$DEST\""
echo "  2. SD 卡插回摄像头,断电再上电"
echo "  3. 等 ~90 秒摄像头启动完成"
echo "  4. CAM_IP=<摄像头IP> ./tools/connect.sh    进 shell"
echo "     CAM_IP=<摄像头IP> ./tools/tail-log.sh   远程看 hack.log"
