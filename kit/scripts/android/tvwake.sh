#!/system/bin/sh
# 亮屏恢复 v3 —— 只把背光与声音原样还回来，不重启 App、不重跑开机流程、不碰广告
LOG=/data/local/tmp/tvscreen.log
ST=/data/local/tmp/tvscreen.off
MB=/data/local/tmp/tvscreen.muted_before
GUARD=/data/local/tmp/tvscreen.guard.pid
PAN=/proc/hisi/msp/panel

[ -f $ST ] || exit 0
T=$(/system/bin/date '+%F %T')

# 1. 清标志、停守护，避免它把刚点亮的背光又压回去
rm -f $ST
if [ -f $GUARD ]; then kill $(cat $GUARD) 2>/dev/null; rm -f $GUARD; fi

# 2. 开背光
echo "blenable 1" > $PAN

# 3. 取消静音（只在我们自己静音过时）
M=0; [ -f $MB ] && M=$(cat $MB)
[ "$M" = 0 ] && /system/bin/input keyevent 164 >/dev/null 2>&1
rm -f $MB

# 4. 绝不主动重启 App；只有进程真的没了（断电冷启动过）才兜底跑一次开机跳转
if ! /system/bin/ps 2>/dev/null | /system/bin/grep -q com.newtv.cboxtv; then
  echo "$T ON   App 进程已不在，兜底执行 bootvideo" >> $LOG
  /system/bin/sh /system/bin/bootvideo
else
  echo "$T ON   BlEnable=TRUE  声音恢复  PID=$(pidof com.newtv.cboxtv)  原画面无广告" >> $LOG
fi
