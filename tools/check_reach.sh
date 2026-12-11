#!/bin/sh
# Проверка проходимости всех комнат настоящей физикой путника (scripts/debug/reach_check.gd).
# По комнате на процесс, параллельно. Usage: tools/check_reach.sh [godot] [jobs]
GODOT=${1:-godot}
JOBS=${2:-4}
OUT=${TMPDIR:-/tmp}/reach
mkdir -p "$OUT"; rm -f "$OUT"/*.txt
ls data/rooms/*.json | xargs -n1 basename | sed 's/\.json$//' | grep -v '^test_' |
  xargs -P "$JOBS" -I{} sh -c "timeout 1500 $GODOT --headless --path . --fixed-fps 60 res://scenes/debug/reach_check.tscn -- {} > $OUT/{}.txt 2>&1"
grep -h "REACH FAIL\|REACH skip" "$OUT"/*.txt
ok=$(grep -h "REACH DONE" "$OUT"/*.txt | sed 's/.*ok=\([0-9]*\).*/\1/' | paste -sd+ | bc)
fail=$(grep -h "REACH DONE" "$OUT"/*.txt | sed 's/.*fail=\([0-9]*\).*/\1/' | paste -sd+ | bc)
rooms=$(grep -l "REACH DONE" "$OUT"/*.txt | wc -l)
total=$(ls "$OUT"/*.txt | wc -l)
echo "REACH TOTAL rooms=$rooms/$total ok=$ok fail=$fail"
[ "$fail" = "0" ] && [ "$rooms" = "$total" ]
