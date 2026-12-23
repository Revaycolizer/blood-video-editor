#!/usr/bin/env bash
# Launch the fluid test on the user's desktop, start the effect, screenshot, measure CPU on/off. Leaves it running.
set -u
export DISPLAY=:1
T=$HOME/pipeline/blood-video-editor/scratch/tmp
export LD_LIBRARY_PATH=$T/wgpu/lib:${LD_LIBRARY_PATH:-}
cd "$T"
nice -n 19 ./fluid > fluid-run.log 2>&1 &
PID=$!
sleep 6
WID=$(wmctrl -l -p | awk -v p="$PID" '$3==p {print $1; exit}')
[ -z "$WID" ] && { echo "NO_WINDOW pid=$PID"; tail -3 fluid-run.log; exit 1; }
eval "$(xwininfo -id "$WID" | awk '/Absolute upper-left X/{print "X="$NF} /Absolute upper-left Y/{print "Y="$NF} /Width/{print "WW="$NF} /Height/{print "HH="$NF}')"
echo "pid=$PID win=$WID origin=$X,$Y size=${WW}x${HH}"
import -window "$WID" fluid-off.png
cpu() { a=$(awk '{print $14+$15}' /proc/$PID/stat); sleep "$1"; b=$(awk '{print $14+$15}' /proc/$PID/stat); echo "$(( (b-a) * 100 / ($1*100) ))"; }
echo "idle CPU before start (5s): $(cpu 5)%"
xdotool mousemove $((X+60)) $((Y+HH-22)) click 1
sleep 3
import -window "$WID" fluid-on-1.png
echo "CPU with fluid on (10s): $(cpu 10)%"
import -window "$WID" fluid-on-2.png
echo "rss_kb=$(awk '/VmRSS/{print $2}' /proc/$PID/status) threads=$(awk '/Threads/{print $2}' /proc/$PID/status)"
xdotool mousemove $((X+60)) $((Y+HH-22)) click 1
sleep 3
echo "CPU after turning off (5s): $(cpu 5)%"
xdotool mousemove $((X+60)) $((Y+HH-22)) click 1
echo "left running with the effect on, pid=$PID"
