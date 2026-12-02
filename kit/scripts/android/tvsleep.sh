#!/system/bin/sh
# 熄屏保活 v3 —— 只关屏幕与声音，系统保持 Awake、网络不断、App 不重启
# 关键：海思 /proc/hisi/msp/panel 的 "blenable 0" 直接断背光；
#       绝不用 input keyevent 223 / goToSleep，那会真休眠并在唤醒时重启 App→开屏广告卡死
LOG=/data/local/tmp/tvscreen.log
ST=/data/local/tmp/tvscreen.off
MB=/data/local/tmp/tvscreen.muted_before
GUARD=/data/local/tmp/tvscreen.guard.pid
PAN=/proc/hisi/msp/panel

[ -f $ST ] && exit 0
T=$(/system/bin/date '+%F %T')

# 1. 堵死系统自动熄屏 / 屏保 / 休眠路径
/system/bin/settings put system screen_off_timeout 2147483647 >/dev/null 2>&1
/system/bin/settings put global stay_on_while_plugged_in 7 >/dev/null 2>&1
/system/bin/settings put secure screensaver_enabled 0 >/dev/null 2>&1
/system/bin/settings put secure screensaver_activate_on_sleep 0 >/dev/null 2>&1
/system/bin/settings put secure screensaver_activate_on_dock 0 >/dev/null 2>&1
/system/bin/settings put secure sleep_timeout -1 >/dev/null 2>&1

# 2. 关背光（BlEnable/PowerOn → FALSE，Tcon 与接口仍 TRUE，亮屏零延迟）
echo "blenable 0" > $PAN

# 3. 静音：只在原本未静音时 toggle，避免把状态弄反
M=0
/system/bin/dumpsys audio 2>/dev/null | grep -A1 -- '- STREAM_MUSIC:' | head -2 | grep -qi 'Muted: true' && M=1
echo $M > $MB
[ "$M" = 0 ] && /system/bin/input keyevent 164 >/dev/null 2>&1

echo 1 > $ST

# 4. 守护：厂商服务若把背光改回 TRUE，重新压成 FALSE（隔夜熄屏必需）
# 注意：>/dev/null 2>&1 必须加。否则守护进程继承 stdout 句柄，
# 遥控器后端 exec 会一直等句柄关闭直到超时（返回 ok:false，但动作其实已生效）
(
  while [ -f $ST ]; do
    /system/bin/grep -q 'BlEnable.*FALSE' $PAN 2>/dev/null || echo "blenable 0" > $PAN
    /system/bin/sleep 5
  done
) >/dev/null 2>&1 &
echo $! > $GUARD

echo "$T OFF  BlEnable=FALSE  M=$M  PID=$(pidof com.newtv.cboxtv)  Awake不变" >> $LOG
