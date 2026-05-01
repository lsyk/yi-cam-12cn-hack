# Changelog

## 0.2.0 — 2026-05-01

加入"阶段 1"运维特性:

- `DISABLE_RECORDING`:可选 killall mp4record / record_event,关闭原厂持续录像。
  实测能把 TF 卡寿命延长 5-10 倍。
- `TIMEZONE`:启动时写 `/etc/TZ`(POSIX 格式)。修掉原厂遗留的 `GMT0BST` 错配。
- `NTP_ENABLE` / `NTP_SERVERS` / `NTP_RESYNC_HOURS`:用 busybox 自带 `ntpd -q`
  做一次性同步;可选周期重同步;同步成功后 `hwclock -w`。
- `WEBHOOK_URL`:用摄像头自带 `/home/curl` 在 `online` / `rtsp_restarted`
  事件时 POST JSON 到任意 HTTP 端点(Home Assistant、n8n 等)。

## 0.1.0 — 2026-04-29

最小可用版本:

- 通过 SD 卡 `/test/equip_test.sh` 钩子 piggyback 原厂 init.sh,不刷固件、可逆
- 启动 `busybox telnetd` 提供 root shell
- 启动 `rtspsvr`(从 fritz-smh/yi-hack 借用的 ARM v5te 静态二进制)
- `WATCHDOG_ENABLE`:rtspsvr 死了自动重启
- `LOG_TRUNCATE` / `LOG_MAX_LINES`:hack.log 不再无限增长
- 配置都在 `yi-hack.cfg`,改完不动主脚本
