#!/system/bin/sh
# 开机自动进入 CCTV-13 新闻全屏
# 原开机视频备份在 /system/bin/bootvideo.orig；v3 备份在 /system/bin/bootvideo.bak.20261111
# 关键1：必须用 monkey 的 LAUNCHER 入口启动，直接 am start MainActivity 会卡空白页
# 关键2：「新闻」标签坐标不写死，开机时用 uiautomator 现场定位，应用改版也不会失效
# 关键3：绝不重复执行。厂商待机唤醒会再次调用本脚本，若重跑 force-stop + monkey
#        就会强制重启央视频 → 必进开屏广告 → 卡在「广告剩余01秒」。
#        判据：央视频进程存在且已在前台，或 uptime 已累计超过 600 秒，都直接跳过。

LOG=/data/local/tmp/bootvideo.log
echo "===== $(date) bootvideo 被调用 =====" >> $LOG

# 每次调用都先堵死自动熄屏 / 屏保 / 休眠，保证系统始终 Awake
/system/bin/settings put system screen_off_timeout 2147483647 >/dev/null 2>&1
/system/bin/settings put global stay_on_while_plugged_in 7 >/dev/null 2>&1
/system/bin/settings put secure screensaver_enabled 0 >/dev/null 2>&1
/system/bin/settings put secure screensaver_activate_on_sleep 0 >/dev/null 2>&1
/system/bin/settings put secure screensaver_activate_on_dock 0 >/dev/null 2>&1
/system/bin/settings put secure sleep_timeout -1 >/dev/null 2>&1

# 确保实体电源键守护进程在跑（用 PID 文件判活，ps 里进程名是 sh，不可靠）
PIDF=/data/local/tmp/tvkeyd.pid
if ! ( [ -f $PIDF ] && kill -0 $(cat $PIDF) 2>/dev/null ); then
  ( /system/bin/sh /system/bin/tvkeyd >/dev/null 2>&1 & )
  echo "$(date) 拉起 tvkeyd" >> $LOG
fi

# 第一道：央视频已经在前台 → 是待机唤醒或重复调用，保持现有大屏
FOCUS=$(/system/bin/dumpsys window 2>/dev/null | grep mCurrentFocus | tail -1)
if /system/bin/pidof com.newtv.cboxtv >/dev/null 2>&1 && echo "$FOCUS" | grep -q com.newtv.cboxtv; then
  echo "$(date) 央视频已在前台，跳过跳转（防重启 App 触发开屏广告）" >> $LOG
  exit 0
fi

# 第二道：uptime 累计超过 600 秒说明不是刚冷启动，同样跳过
# 不能用 btime：开机早期 RTC 未校时，btime 会从 2018 跳到当前年份，导致误判
set -- $(cat /proc/uptime)
UP=${1%%.*}
case "$UP" in ''|*[!0-9]*) UP=0 ;; esac
if [ "$UP" -gt 600 ]; then
  echo "$(date) uptime=${UP}s，判定为待机唤醒，跳过跳转，保持现有大屏" >> $LOG
  exit 0
fi

sleep 28

# 清掉可能被系统恢复的残留实例
/system/bin/am force-stop com.newtv.cboxtv
sleep 2

# 用启动器入口打开央视频
/system/bin/monkey -p com.newtv.cboxtv -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 12

# 开屏广告经常卡在「广告剩余01秒」，无条件点一次右上角跳过区（在首页点这里无害）
/system/bin/input tap 1700 65
sleep 15

# 默认坐标（定位失败时兜底）
X=570
Y=163

# 现场定位「新闻」标签；必须先删旧 xml，否则 dump 失败时会读到上次缓存内容而误判
find_news() {
  rm -f /data/local/tmp/ui_boot.xml
  /system/bin/uiautomator dump /data/local/tmp/ui_boot.xml >/dev/null 2>&1
  [ -s /data/local/tmp/ui_boot.xml ] || return 0
  /system/bin/grep -o 'text="新闻"[^>]*bounds="\[[0-9]*,[0-9]*\]\[[0-9]*,[0-9]*\]"' /data/local/tmp/ui_boot.xml 2>/dev/null \
    | /system/bin/grep -o '\[[0-9]*,[0-9]*\]\[[0-9]*,[0-9]*\]' \
    | /system/bin/sed 's/[^0-9]/ /g' | head -1
}

B=$(find_news)
if [ -z "$B" ]; then
  echo "$(date) 界面无节点，疑似开屏广告卡住，再点一次跳过区 (1700,65)" >> $LOG
  /system/bin/input tap 1700 65
  sleep 12
  B=$(find_news)
fi

if [ -n "$B" ]; then
  set -- $B
  if [ $# -eq 4 ]; then
    X=$(( ($1 + $3) / 2 ))
    Y=$(( ($2 + $4) / 2 ))
    echo "$(date) 定位成功：bounds=[$1,$2][$3,$4] 中心=($X,$Y)" >> $LOG
  else
    echo "$(date) 解析异常，用兜底坐标 ($X,$Y)" >> $LOG
  fi
else
  echo "$(date) 未找到「新闻」标签，用兜底坐标 ($X,$Y)" >> $LOG
fi

# 点顶部「新闻」标签
/system/bin/input tap $X $Y
sleep 11

# 点左上角播放区域，进入全屏
/system/bin/input tap 533 498

echo "$(date) 完成" >> $LOG
