#!/system/bin/sh
# 实体红键守护 v5 —— 按一下熄屏+静音，再按一下亮屏+恢复声音
#
# 2026-11-11 现场确诊并修正的三个坑：
#  bug1: keylayout 把 key 116 映射成 F1，只影响 framework 层 keycode；
#        getevent -l 打印的是【内核 scancode 名】，116 永远是 KEY_POWER。
#        v2/v3 匹配 *KEY_F1*，实体红键从未被守护看到过。
#  bug2: getevent -c 1 读 1 个事件就退出并关闭 evdev client，
#        同一次按键余下的事件（含 KEY_POWER DOWN）在 close 时被内核丢弃。
#  bug3: 只监听 event0 不够。keylayout Vendor_0001_Product_0001.kl 同时对应
#        event0「Hi keyboard」和 event5「Vitual input for TPV_FAC」，
#        另有 event6「RCSP」蓝牙遥控器。改为多设备并发监听，任一命中即触发。
#
# 读法：-c 3 一次读满一次按键的「按下序列」，正常退出会 flush stdout，
#       绕开 getevent 输出到管道/文件时的 libc 全缓冲；每个设备独立监听，
#       互不挤占事件计数。共享 /proc/uptime 秒级去抖，防 DOWN/UP 重复触发。
LOG=/data/local/tmp/tvscreen.log
ST=/data/local/tmp/tvscreen.off
PIDF=/data/local/tmp/tvkeyd.pid
LAST=/data/local/tmp/tvkey.last
DEVS="/dev/input/event0 /dev/input/event2 /dev/input/event4 /dev/input/event5 /dev/input/event6"

if [ -f $PIDF ] && kill -0 $(cat $PIDF) 2>/dev/null; then
  exit 0
fi
echo $$ > $PIDF
echo "$(/system/bin/date '+%F %T') tvkeyd v5 启动，多设备监听：$DEVS" >> $LOG

switch_screen() {
  U=$(/system/bin/cut -d. -f1 /proc/uptime)
  L=$(cat $LAST 2>/dev/null || echo 0)
  case "$U" in ''|*[!0-9]*) U=0 ;; esac
  case "$L" in ''|*[!0-9]*) L=0 ;; esac
  if [ $((U - L)) -lt 1 ]; then return 0; fi
  echo $U > $LAST
  if [ -f $ST ]; then
    /system/bin/sh /system/bin/tvwake
    ACT=ON
  else
    /system/bin/sh /system/bin/tvsleep
    ACT=OFF
  fi
  echo "$(/system/bin/date '+%F %T') 实体红键触发 → $ACT  PID=$(/system/bin/pidof com.newtv.cboxtv)" >> $LOG
}

for DEV in $DEVS; do
  (
    while :; do
      EV=$(/system/bin/getevent -c 3 -l $DEV 2>/dev/null)
      if [ -z "$EV" ]; then /system/bin/sleep 1; continue; fi
      case "$EV" in
        *KEY_POWER*|*KEY_SLEEP*|*KEY_F1*|*KEY_STANDBY*) switch_screen ;;
      esac
    done
  ) >/dev/null 2>&1 &
done
wait
