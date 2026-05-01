# yi-cam-12cn-hack

让卡在 `1.8.7.0C` **SD 降级被锁**的早期国行小蚁 720P 摄像头,在**不刷固件**的前提下吐出 RTSP 流并能接进 Home Assistant 等智能家居系统。

> 这是一个针对单一型号、单一固件、被官方 OTA 堵死降级路径的特殊场景的解决方案。
> 如果你有 `Yi 1080P Home`、`Yi Dome`、`Yi Outdoor` 等其它型号,**应该用上游的
> [roleoroleo/yi-hack-MStar](https://github.com/roleoroleo/yi-hack-MStar) 或
> [roleoroleo/yi-hack-Allwinner-v2](https://github.com/roleoroleo/yi-hack-Allwinner-v2)**,功能丰富得多。

## 适用范围

| 项 | 值 |
|---|---|
| 设备 | 小蚁 1 代家庭摄像头 720P (`12CN0NL`) |
| SoC | HiSilicon **Hi3518E** (ARMv5te) |
| WiFi | Broadcom **BCM43143** (ra0 接口) |
| 序列号前缀 | `12CN…` |
| 固件 | `1.8.7.0C_201705091058`(其它 1.8.7.0x 大概率也行) |
| App | 仅国内版"小蚁智能摄像机";国际版报 *"can only be used in China"* |

如果你的摄像头能通过原厂 SD 降级到 `1.8.5.x`,**先走标准 [yi-hack-v3](https://github.com/shadow-1/yi-hack-v3) 路线**,功能更完整。本仓库专门给降不下去的设备。

## 为什么要做这个

- 1.8.6.1 之后小蚁加了**硬件级写保护**,SD 卡放 `home/` 目录的标准刷机路径直接被 bootloader 拒绝。
- 想用 RTSP / Home Assistant 集成的人卡在这版上没法装现有 hack 项目。
- 但 `/home/init.sh` 里**保留了一个调试钩子**:
  ```sh
  if [ -f "/home/hd1/test/equip_test.sh" ]; then
      /home/hd1/test/equip_test.sh
      exit
  fi
  ```
  这个钩子没被锁,我们就在里面 piggyback 自己的逻辑,完成后 `exec /home/init.sh` 让原厂启动继续走。
- 所有自定义只在 SD 卡 `/test/` 目录,**flash 一字节都不动**,拔卡即恢复。

## 当前能力

- ✅ telnet 23(root,无密码)
- ✅ RTSP 主+子码流
  - `rtsp://<cam>:554/ch0_0.h264` 主码流(1280×720,15fps)
  - `rtsp://<cam>:554/ch0_1.h264` 子码流(640×360,15fps)
- ✅ rtspsvr 看门狗(挂了自动重启)
- ✅ 关原厂持续录像 → **TF 卡寿命可延 5-10 倍**
- ✅ 时区配置 + busybox `ntpd` 周期同步(默认每天)
- ✅ 启动 / 重启事件 → HTTP Webhook(可接 Home Assistant、n8n 等)
- ✅ 日志截断,hack.log 不再无限增长
- ⚙️ 可选关云端(`DISABLE_CLOUD=1`)
- ❌ 不支持 ONVIF / PTZ / 双向音频(硬件本身没 PTZ)

## 目录结构

```
.
├── sd/                          SD 卡 /test/ 目录的内容
│   ├── equip_test.sh            启动钩子(piggyback 原厂 init.sh)
│   ├── yi-hack.cfg.example      配置模板,首次使用复制为 yi-hack.cfg
│   └── rtspsvrM                 ARM v5te 静态 RTSP 服务(GPL-3.0,fritz-smh/yi-hack)
├── tools/                       Mac/Linux 本地辅助
│   ├── deploy.sh                同步 sd/ → 挂载好的 SD 卡
│   ├── connect.sh               一键 telnet 进去
│   ├── snapshot.sh              ffmpeg 抓单帧 jpg
│   └── tail-log.sh              远程跟 hack.log
└── docs/
    └── recovery.md              恢复原厂状态
```

## 快速上手

### 1. 准备 SD 卡(一次性)

- 容量 **≤ 32GB**
- 格式 **FAT32**(用 SD Card Formatter 全盘格式化最稳)
- 高耐久卡(WD Purple SC、SanDisk High Endurance)长期稳定性更好

### 2. 复制并编辑配置

```bash
git clone https://github.com/lsyk/yi-cam-12cn-hack.git
cd yi-cam-12cn-hack
cp sd/yi-hack.cfg.example sd/yi-hack.cfg
# 编辑 sd/yi-hack.cfg 按需调整(默认值已经是合理推荐)
```

### 3. 准备 RTSP 二进制

`sd/rtspsvrM` 是从 fritz-smh/yi-hack 借来的二进制(GPL-3.0)。如果克隆下来没自带:

```bash
curl -fsSLo sd/rtspsvrM \
  https://raw.githubusercontent.com/fritz-smh/yi-hack/master/sd/test/rtspsvrM
```

### 4. 同步到 SD 卡

```bash
# macOS,SD 卡默认挂在 /Volumes/NO NAME
./tools/deploy.sh
diskutil eject "/Volumes/NO NAME"
```

### 5. 装回摄像头

1. SD 卡插摄像头
2. 拔电源 → 重新通电
3. 等约 90 秒(原厂 init + 我们的 piggyback 流程)
4. 摄像头一切正常工作,**外加**:
   - `telnet <cam>` 能进 root shell
   - `rtsp://<cam>:554/ch0_0.h264` 出图
   - 配置的 webhook URL 收到 `online` 事件

### 6. 验证

```bash
CAM_IP=192.168.x.x ./tools/connect.sh
# 进 shell 后:
cat /home/hd1/test/hack.log    # 看启动流程
date                            # 时区/NTP 是否生效
ps | grep rtspsvr               # rtspsvr 应该在
netstat -ln | grep 554          # 554 端口监听

# 拉流测试:
ffplay rtsp://192.168.x.x:554/ch0_0.h264
```

## 配置项一览(`sd/yi-hack.cfg`)

| 键 | 默认 | 含义 |
|---|---|---|
| `RTSP_ENABLE` | 1 | 是否启动 rtspsvr |
| `RTSP_BIN` | rtspsvrM | 用哪个版本(K/M/I) |
| `DISABLE_RECORDING` | 1 | killall mp4record,**强烈建议开**(延 TF 寿命) |
| `DISABLE_CLOUD` | 0 | 是否 kill cloud/cloudAPI/p2p_tnp 断外网 |
| `TIMEZONE` | CST-8 | POSIX 时区(中国 CST-8;不设保留原厂) |
| `NTP_ENABLE` | 1 | 启用 busybox ntpd 同步时间 |
| `NTP_SERVERS` | 阿里云+CF+pool | 多个用空格分隔 |
| `NTP_RESYNC_HOURS` | 24 | 每 N 小时重新同步;0 = 只开机一次 |
| `WEBHOOK_URL` | (空) | HTTP POST 事件推送目标 URL,空则不推 |
| `WATCHDOG_ENABLE` | 1 | rtspsvr 挂了自动重启 |
| `WATCHDOG_INTERVAL` | 15 | 看门狗轮询间隔(秒) |
| `LOG_TRUNCATE` | 1 | 每次开机清空 hack.log |
| `LOG_MAX_LINES` | 2000 | 运行中超过这行数自动截尾 |

## Webhook 事件格式

非空 `WEBHOOK_URL` 时,以下事件会 POST JSON:

```json
{
  "camera": "tinkerboard",
  "event": "online",
  "detail": "ip=192.168.x.x rtsp=1 rec_off=1 cloud_off=0",
  "ts": "2026-05-01T20:12:34"
}
```

事件类型:
- `online` — 摄像头启动完成,RTSP 已就绪
- `rtsp_restarted` — 看门狗检测到 rtspsvr 死了并重启了

接到 Home Assistant 用 `RESTful` 触发器,n8n 用 webhook 节点都能直接消费。

## 工作原理

```
  电源上电
     ↓
  /etc/init.d/rcS   (原厂)
     ↓
  /home/init.sh     (原厂)
     ↓
  if [ -f /home/hd1/test/equip_test.sh ]; then
      ./equip_test.sh    ← 我们的钩子接管
      exit
  fi
     ↓
  我们的 equip_test.sh:
    1. 改名 equip_test.sh.done(防止下次循环)
    2. 立刻起 telnetd
    3. 后台:等 ra0 拿 IP → 等 rmm 起 → NTP 同步 → 关录像/关云 → 起 rtspsvr → 推 webhook → 看门狗循环
    4. exec /home/init.sh  ← 让原厂启动剩余流程继续(这次 equip_test.sh 不存在了,跳过 if)
     ↓
  正常工作
```

关键点:**flash 一字节都不改**。我们只是在原厂留的钩子里塞了自己的逻辑,然后让原厂继续启动。拔 SD 卡 / 删除 `/test/equip_test.sh` 即恢复。

## 文档

- [docs/recovery.md](docs/recovery.md) — 恢复原厂状态的几种方法

## 兼容性 / 已知约束

- **flash 真的就只读**(jffs2 上 SPI NOR 16MB,寿命短到没人敢写),所以本项目所有改造**都只在 SD 卡上**,设备被 reset / 拔卡 / 换卡 即彻底恢复
- 国际版 Yi Home App 不认这台("only be used in China"),配网必须用**国内版"小蚁智能摄像机"** App
- `1.8.7.0C` 是 SD 降级被堵的版本,**不要试 SD 卡放 home 目录降级,浪费时间**
- 摄像头不能离开它当前的 WiFi —— 配网信息存 flash conf 分区,通过 App 改 WiFi 密码可能让它走丢
- TF 卡建议**高耐久款**,即使我们关掉了原厂录像,日志和录像备份等也会写

## 致谢与上游

本项目是站在巨人肩膀上的小补丁:

- [fritz-smh/yi-hack](https://github.com/fritz-smh/yi-hack) — 最早发现 `equip_test.sh` 钩子机制,提供了我们用的 `rtspsvrM` 二进制(GPL-3.0)
- [shadow-1/yi-hack-v3](https://github.com/shadow-1/yi-hack-v3) — 标准的 1.8.5/1.8.6 路线参考实现
- [roleoroleo/yi-hack-MStar](https://github.com/roleoroleo/yi-hack-MStar) — 1080P MStar 平台的成熟方案,功能丰富
- [roleoroleo/yi-hack-Allwinner-v2](https://github.com/roleoroleo/yi-hack-Allwinner-v2) — 全志方案
- [heitara/yi-home-12cn](https://github.com/heitara/yi-home-12cn) — 12CN 解锁国际可用的早期工作
- 另外受 `controsensi.blogspot.com` / `diy.2pmc.net` 上几位摄像头玩家的逆向笔记启发

## License

GPL-3.0(为了和上游 `rtspsvrM` 兼容)。详见 [LICENSE](LICENSE)。

## 路线图

短期(`v0.3.0` 候选):
- [ ] busybox httpd 起一个简单状态页(uptime / RTSP 状态 / hack.log 尾部),浏览器看不用 telnet
- [ ] HTTP `/snapshot.jpg` 接口,无需 RTSP 客户端

中期:
- [ ] dropbear 静态二进制替换 telnet,支持密码 + 加密
- [ ] 简单运动检测(基于 RTSP 流的帧差),触发 webhook 推送
- [ ] mDNS / Avahi 发现

不打算做:
- ❌ ONVIF(需要稳定的 onvif_simple_server 静态二进制,Hi3518E 上要重新编译)
- ❌ PTZ(硬件不支持)
- ❌ 替换原厂 mini_httpd 提供完整 Web UI(他们做法是整体替换 home 分区,我们只能并存)
- ❌ 在线 hack 自更新(需要刷 flash)
