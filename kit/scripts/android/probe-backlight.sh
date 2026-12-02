#!/system/bin/sh
# 背光 / 声音接口一次性探测（只读为主，不改动系统状态）
echo "===== $(date '+%F %T') 背光接口探测 ====="

echo "--- 1. /sys/class/backlight ---"
ls -la /sys/class/backlight/ 2>&1
for f in /sys/class/backlight/*/brightness; do
  [ -e "$f" ] || continue
  d=${f%/brightness}
  echo "NODE $f = $(cat $f 2>/dev/null) | max=$(cat $d/max_brightness 2>/dev/null) | actual=$(cat $d/actual_brightness 2>/dev/null) | $(ls -l $f 2>/dev/null)"
done

echo "--- 2. /sys/class/leds ---"
ls -la /sys/class/leds/ 2>&1 | head -30
for f in /sys/class/leds/*/brightness; do
  [ -e "$f" ] || continue
  d=${f%/brightness}
  echo "LED  $f = $(cat $f 2>/dev/null) | max=$(cat $d/max_brightness 2>/dev/null) | $(ls -l $f 2>/dev/null)"
done

echo "--- 3. 全盘 brightness / blank 节点 ---"
find /sys /proc -maxdepth 7 \( -iname 'brightness' -o -iname '*backlight*' -o -iname 'blank' -o -iname '*pwm*' -o -iname '*panel*' \) 2>/dev/null | head -50

echo "--- 4. framebuffer blank ---"
ls -la /sys/class/graphics/fb0/blank /sys/class/graphics/fb0/state 2>&1
echo "fb0/blank = $(cat /sys/class/graphics/fb0/blank 2>/dev/null)"

echo "--- 5. /proc/hisi/msp 与 /proc/msp ---"
ls /proc/hisi/msp/ 2>/dev/null | head -40
ls /proc/msp/ 2>/dev/null | head -40
echo "--- panel 前 30 行 ---"
head -30 /proc/hisi/msp/panel 2>/dev/null
echo "--- 写 help 后回读 ---"
echo help > /proc/hisi/msp/panel 2>&1 && echo "help 写入无报错"
head -30 /proc/hisi/msp/panel 2>/dev/null

echo "--- 6. 厂商显示工具 ---"
for c in hidisp hisi_display disp tvhal tinymix amixer cmd service; do
  p=$(which $c 2>/dev/null); echo "$c -> ${p:-无}"
done
hidisp -h 2>&1 | head -25

echo "--- 7. 音频当前状态 ---"
dumpsys audio 2>/dev/null | grep -iE 'STREAM_MUSIC|mute|volume' | head -18

echo "--- 8. 平台 ---"
getprop ro.build.version.release
getprop ro.hardware
getprop ro.product.board
echo "===== 探测结束 ====="
