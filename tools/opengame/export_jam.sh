#!/bin/sh
# The OpenGame jam build, in one command (docs/fullgame/opengame/notes/JAM.md). From the project root:
#   sh tools/opengame/export_jam.sh            export "Web Jam" to publish/opengame/luxel/, then prove it
#   sh tools/opengame/export_jam.sh --check    prove the existing export only
# The export runs from its own project, publish/opengame/stage (tools/opengame/stage_jam.py): luxel/ only, a fresh
# project.godot, the jam icon and web page. Proof: origin_check on the staged files (nothing from before the jam),
# jam_check on the pack (nothing outside luxel/, no demo wording), the demo smoke on the pack
# (`LUXEL DEMO SMOKE PASS rooms=17`), the pack size. Every Godot job goes through tests/luxel/glock.sh.
# Never deploys: the OpenGame upload is the coordinator's, with Marwan.
set -e
cd "$(dirname "$0")/../.."
OUT=publish/opengame/luxel
LOG=publish/opengame/jam_export.log
STAGE=publish/opengame/stage
if [ "$1" != "--check" ]; then
	mkdir -p "$OUT"
	rm -f "$OUT"/index.*
	python3 tools/opengame/stage_jam.py
	# FINALE=1: the staged copy ships the new ending switched on (LxFinale.ON); the source tree keeps it off.
	if [ "$FINALE" = "1" ]; then
		sed -i '' 's/^const ON: bool = false$/const ON: bool = true/' "$STAGE/luxel/finale/finale.gd"
		grep -q '^const ON: bool = true$' "$STAGE/luxel/finale/finale.gd" || { echo "FINALE=1: switch not flipped"; exit 1; }
		echo "staged with the finale ON"
	fi
	sh tests/luxel/glock.sh --headless --path "$PWD/$STAGE" --import > "$LOG" 2>&1 || { tail -30 "$LOG"; exit 1; }
	sh tests/luxel/glock.sh --headless --path "$PWD/$STAGE" --export-release "Web Jam" "$PWD/$OUT/index.html" >> "$LOG" 2>&1 || { tail -30 "$LOG"; exit 1; }
	echo "exported: $OUT ($(grep -ci 'error' "$LOG") lines with 'error' in $LOG)"
fi
python3 tools/opengame/origin_check.py --quiet "$STAGE/luxel" "$STAGE/jam_web" | tail -25
sh tests/luxel/glock.sh --headless --path . --fixed-fps 60 res://tests/luxel/jam_check.tscn -- jam "pack=$PWD/$OUT/index.pck" 2>&1 | grep -E "^JAM CHECK|^  - "
sh tests/luxel/glock.sh --headless --main-pack "$OUT/index.pck" --fixed-fps 60 res://luxel/core/demo_smoke.tscn -- jam arcade 2>&1 | grep -E "LUXEL DEMO SMOKE|DEMO SMOKE arcade|DEMO SMOKE error|^  "
du -sh "$OUT" "$OUT/index.pck" "$OUT/index.wasm" 2>/dev/null
