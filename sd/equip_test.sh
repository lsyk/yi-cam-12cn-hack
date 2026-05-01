#!/bin/sh
# Yi 1 代 720P (12CN, Hi3518E + BCM43143) 启动钩子
# stock 1.8.7.0C 通过 /home/init.sh 调用本脚本,我们处理完 exec 回去
# 我们 piggyback 原厂 init.sh,额外提供:
#   - telnetd (root, 无密码)
#   - rtspsvr (从 fritz-smh/yi-hack 拿来的 ARM 二进制)
#   - 可选:关云、关原厂录像、NTP 同步、HTTP webhook、看门狗、日志截断
# 配置在同目录下 yi-hack.cfg

SD=/home/hd1/test
LOG=$SD/hack.log
CFG=$SD/yi-hack.cfg

# ----- 默认值,会被 cfg 覆盖 -----
RTSP_ENABLE=1
RTSP_BIN=rtspsvrM
DISABLE_RECORDING=0
DISABLE_CLOUD=0
TIMEZONE=""
NTP_ENABLE=0
NTP_SERVERS="pool.ntp.org"
NTP_RESYNC_HOURS=24
WEBHOOK_URL=""
WATCHDOG_ENABLE=1
WATCHDOG_INTERVAL=15
LOG_TRUNCATE=1
LOG_MAX_LINES=2000

[ -f "$CFG" ] && . "$CFG"

# ----- 日志 -----
if [ "$LOG_TRUNCATE" = "1" ]; then
    echo "=== $(date) start (truncated) ===" > "$LOG"
else
    echo "=== $(date) start (append) ===" >> "$LOG"
fi
sync

log() { echo "[$(date '+%H:%M:%S')] $*" >> "$LOG"; sync; }

log "cfg: rtsp=$RTSP_ENABLE bin=$RTSP_BIN rec_off=$DISABLE_RECORDING cloud_off=$DISABLE_CLOUD ntp=$NTP_ENABLE wdt=$WATCHDOG_ENABLE webhook=$([ -n "$WEBHOOK_URL" ] && echo on || echo off)"

# ----- 改名自己,防止 init.sh 循环调用 -----
mv "$SD/equip_test.sh" "$SD/equip_test.sh.done" 2>/dev/null
sync

# ----- 时区:在 NTP 之前设,这样 NTP 后 date 显示就对了 -----
if [ -n "$TIMEZONE" ]; then
    echo "$TIMEZONE" > /etc/TZ
    log "TZ set to: $TIMEZONE"
fi

# ----- 立刻起 telnetd,起码能 telnet 进去 debug -----
busybox telnetd -l /bin/sh >> "$LOG" 2>&1 &
log "telnetd pid=$!"

# ----- HTTP webhook 推送(curl 在 /home/curl) -----
webhook() {
    local event="$1"
    local detail="$2"
    [ -z "$WEBHOOK_URL" ] && return 0
    [ -x /home/curl ] || return 1
    LD_LIBRARY_PATH=/home/libusr /home/curl -fsS -m 5 \
        -H "Content-Type: application/json" \
        -X POST "$WEBHOOK_URL" \
        -d "{\"camera\":\"$(hostname)\",\"event\":\"$event\",\"detail\":\"$detail\",\"ts\":\"$(date '+%Y-%m-%dT%H:%M:%S')\"}" \
        >/dev/null 2>&1
}

# ----- NTP 同步(busybox ntpd -q 一次性) -----
ntp_sync() {
    [ "$NTP_ENABLE" = "1" ] || return 0
    local args=""
    for s in $NTP_SERVERS; do args="$args -p $s"; done
    log "NTP syncing: $NTP_SERVERS"
    /usr/sbin/ntpd -q -n $args >> "$LOG" 2>&1
    local rc=$?
    if [ "$rc" = "0" ]; then
        /sbin/hwclock -w 2>/dev/null
        log "NTP done; hw clock written. now=$(date)"
    else
        log "NTP failed (rc=$rc)"
    fi
}

# ----- 后台流程:等原厂 init 把 wifi/rmm 拉好,再起业务 -----
(
    # 等 ra0 拿到 IP
    IP=""
    for i in $(seq 1 180); do
        IP=$(ifconfig ra0 2>/dev/null | grep 'inet addr' | awk -F: '{print $2}' | awk '{print $1}')
        [ -n "$IP" ] && break
        sleep 1
    done
    log "ra0 IP=$IP"

    # 等 rmm 进程
    for i in $(seq 1 60); do
        pidof rmm >/dev/null 2>&1 && break
        sleep 1
    done
    log "rmm pid=$(pidof rmm)"
    sleep 5

    # NTP 第一次同步(网络 + rmm 都已经起来了)
    ntp_sync

    # 关云端
    if [ "$DISABLE_CLOUD" = "1" ]; then
        for proc in cloud cloudAPI p2p_tnp goolink; do
            killall "$proc" 2>/dev/null && log "killed $proc"
        done
    fi

    # 关原厂录像(省 TF 寿命)
    if [ "$DISABLE_RECORDING" = "1" ]; then
        for proc in mp4record record_event; do
            killall "$proc" 2>/dev/null && log "killed $proc (recording disabled)"
        done
    fi

    # 启动 rtspsvr
    start_rtsp() {
        cp "$SD/$RTSP_BIN" /tmp/rtspsvr 2>/dev/null
        chmod +x /tmp/rtspsvr
        cd /home && /tmp/rtspsvr >> "$LOG" 2>&1 &
        sleep 2
    }

    if [ "$RTSP_ENABLE" = "1" ]; then
        if [ -f "$SD/$RTSP_BIN" ]; then
            start_rtsp
            log "rtspsvr started, pid=$(pidof rtspsvr) $(pidof $RTSP_BIN)"
        else
            log "ERROR: $SD/$RTSP_BIN not found"
        fi
    fi

    sleep 3
    log "ports: $(netstat -ln 2>/dev/null | grep LISTEN | awk '{print $4}' | tr '\n' ' ')"

    # 启动事件 webhook
    webhook online "ip=$IP rtsp=$RTSP_ENABLE rec_off=$DISABLE_RECORDING cloud_off=$DISABLE_CLOUD"

    # ----- 看门狗 / NTP 周期同步 / 日志轮转 三合一定时循环 -----
    if [ "$WATCHDOG_ENABLE" = "1" ] && [ "$RTSP_ENABLE" = "1" ]; then
        log "watchdog active, interval=${WATCHDOG_INTERVAL}s ntp_resync=${NTP_RESYNC_HOURS}h"
        last_ntp=$(date +%s)
        while true; do
            sleep "$WATCHDOG_INTERVAL"

            # 日志超长截尾
            if [ -f "$LOG" ]; then
                lines=$(wc -l < "$LOG")
                if [ "$lines" -gt "$LOG_MAX_LINES" ]; then
                    tail -n "$LOG_MAX_LINES" "$LOG" > "$LOG.tmp" && mv "$LOG.tmp" "$LOG"
                    sync
                fi
            fi

            # NTP 周期重同步
            if [ "$NTP_ENABLE" = "1" ] && [ "$NTP_RESYNC_HOURS" -gt 0 ]; then
                now=$(date +%s)
                resync_sec=$((NTP_RESYNC_HOURS * 3600))
                if [ $((now - last_ntp)) -ge "$resync_sec" ]; then
                    ntp_sync
                    last_ntp=$(date +%s)
                fi
            fi

            # rtspsvr 还在?
            if ! pidof rtspsvr >/dev/null 2>&1 && ! pidof "$RTSP_BIN" >/dev/null 2>&1; then
                log "WATCHDOG: rtspsvr is dead, restarting"
                start_rtsp
                log "WATCHDOG: rtspsvr restarted, pid=$(pidof rtspsvr) $(pidof $RTSP_BIN)"
                webhook rtsp_restarted "watchdog"
            fi
        done
    fi
) &

log "exec /home/init.sh"
sync
exec /home/init.sh
