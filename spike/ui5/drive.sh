#!/bin/bash
# Item-5 driver: run ui5, click timer, drag handle, screenshots, idle CPU. Run from ~/pipeline/blood-video-editor.
export DISPLAY=:1 TMPDIR=$PWD/scratch/tmp
T=$TMPDIR
cd $PWD
nice -n 19 taskset -c 0-2,6-8 $T/ui5 > $T/ui5-run.log 2>&1 &
PID=$!
sleep 4
WID=$(xdotool search --pid $PID | tail -1)
echo "pid=$PID wid=$WID"; xdotool getwindowgeometry $WID
xdotool windowactivate --sync $WID; sleep 0.5; X=$(xwininfo -id $WID | awk "/Absolute upper-left X/{print \$4}"); Y=$(xwininfo -id $WID | awk "/Absolute upper-left Y/{print \$4}"); echo "origin $X $Y"
shot() { import -window $WID $T/$1 2>/dev/null || scrot -u $T/$1; }
cpu() { awk '{print $14+$15}' /proc/$PID/stat; }
shot ui5-0.png
c0=$(cpu); sleep 3; c1=$(cpu); echo "cpu_ticks_3s_before_timer=$((c1-c0)) (100/s)"
xdotool mousemove $((X+40)) $((Y+40)); sleep 0.4; xdotool mousedown 1; sleep 0.15; xdotool mouseup 1
sleep 2.2; shot ui5-ticks.png
c0=$(cpu); sleep 3
shot ui5-ticks2.png
echo "cpu_ticks_3s_while_ticking=$(( $(cpu)-c0 ))"
sleep 2
HX=$((X+60)); HY=$((Y+268))
xdotool mousemove $HX $HY; sleep 0.4; xdotool mousedown 1; sleep 0.3
for i in 1 2 3 4 5; do xdotool mousemove $((HX+i*10)) $((HY+i*4)); sleep 0.2; done
xdotool mouseup 1
sleep 0.5; shot ui5-drag.png
c0=$(cpu); sleep 5; echo "cpu_ticks_5s_idle=$(( $(cpu)-c0 ))"
grep -E "VmRSS|Threads" /proc/$PID/status
ls -l $T/ui5
kill $PID; sleep 0.5
echo ---LOG; cat $T/ui5-run.log | head -20
