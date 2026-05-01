# 完全恢复原厂状态

我们的 hack **完全在 SD 卡上**,不动 flash,所以恢复最简单。

## 方法 1:拔卡

直接断电拔 SD 卡,不插卡上电——摄像头按原厂行为启动,不再有 telnet/RTSP。

## 方法 2:清空 SD 卡 /test/ 目录

```bash
rm -rf "/Volumes/NO NAME/test/"
diskutil eject "/Volumes/NO NAME"
```

## 方法 3:回到原厂 + 重新配网

如果想让摄像头重新走小蚁 App 配网流程:

1. 断电
2. 拔 SD 卡
3. 通电后按住底部 reset 5-10 秒,等中文语音"恢复出厂"
4. 用国内版小蚁 App 重新加 WiFi

## 注意

- 原厂 `/home/init.sh` 我们**没有改过任何字节**,只是通过它的 hook 调用我们脚本然后被 exec 替换。重启进入恢复模式后一切回到原厂
- WiFi 密码、配对信息存在 flash 的 conf 分区,不会因为拔卡而丢
- App 配对的小蚁账号信息在云端,有需要要从原账号解绑
