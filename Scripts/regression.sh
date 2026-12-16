#!/bin/bash
# Muyan regression suite: unit tests + core GUI signal/probe checks + live remote check.
# Usage: bash Scripts/regression.sh [--skip-tests] [--no-build]
set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BIN="$ROOT/.build/release/Muyan"
LOG_DIR="${TMPDIR:-/tmp}/muyan_regression"
mkdir -p "$LOG_DIR"

SKIP_TESTS=0
NO_BUILD=0
for arg in "$@"; do
  case "$arg" in
    --skip-tests) SKIP_TESTS=1 ;;
    --no-build) NO_BUILD=1 ;;
  esac
done

PASS=0
FAIL=0
FAILED_NAMES=""

kill_app() {
  pkill -f "$BIN" 2>/dev/null || true
  sleep 0.35
}

if [ "$NO_BUILD" != "1" ] && [ ! -x "$BIN" ]; then
  echo "==> building release binary…"
  (cd "$ROOT" && swift build -c release) || { echo "FAIL: swift build"; exit 1; }
fi
if [ ! -x "$BIN" ]; then
  echo "FAIL: binary not found at $BIN"
  exit 1
fi

record() {
  local name="$1" ok="$2"
  if [ "$ok" = "1" ]; then
    PASS=$((PASS + 1))
    printf '  PASS  %s\n' "$name"
  else
    FAIL=$((FAIL + 1))
    FAILED_NAMES="$FAILED_NAMES $name"
    printf '  FAIL  %s\n' "$name"
  fi
}

if [ "$SKIP_TESTS" != "1" ]; then
  echo "==> swift test"
  (cd "$ROOT" && swift test > "$LOG_DIR/tests.log" 2>&1)
  if [ $? -eq 0 ]; then
    record "swift test (MuyanTests + MuyanCoreTests)" 1
  else
    record "swift test (MuyanTests + MuyanCoreTests)" 0
  fi
fi

echo "==> fixture"
kill_app
env SD_SMOKE_FIXTURE=1 timeout 8 "$BIN" > "$LOG_DIR/FIXTURE.log" 2>&1 || true
if grep -qF "FIXTURE_OK" "$LOG_DIR/FIXTURE.log" && [ -f /tmp/muyan_pdf_test.pdf ]; then
  record "FIXTURE (/tmp/muyan_pdf_test.pdf)" 1
else
  record "FIXTURE (/tmp/muyan_pdf_test.pdf)" 0
fi

# name|timeout|literal expected substring
PROBES=(
  "FRAGSYNC|12|FRAGSYNC_STEP2: editorVisible=Optional(2)"
  "CLICKADV|12|CLICKADV_AFTER: {\"visible\":1,\"cur\":1}"
  "BLACKLOGIC|12|BLACKLOGIC_NEXT_WORKS: editor={\"h\":2,\"black\":false,\"navLock\":false} audience={\"h\":2,\"black\":false,\"navLock\":false}"
  "P9|16|P9_END: presenting=false awake=false frozen=false break=false"
  "P9B|16|P9B_TOVERTIME: elapsed=4 running=true target=2 label=-00:02 red=true mode=countdown color=red"
  "V3|14|V3_END: page=[第 1 / 3 页 ▾] overview=[总览] curtain=[幕布 ▾]"
  "P10|14|P10_MANAGER: visible=true"
  "P10ANNOT|12|P10ANNOT: ok=true pages=2 p1:anns=1[Ink],bounds=(0.0, 0.0, 1280.0, 720.0) | p2:anns=1[Ink]"
  "P10FRAME|14|P10FRAME_PREV: idx=0"
  "P10NAV|12|P10NAV_BACKLIST: visible=true rows=3 sel=-1 grid=false items=3"
  "P10SPLIT|16|P10SPLIT_OFF: {\"nw\":1600,\"nh\":900,\"src\":\"muyan-pdf://page/0?file=/tmp/muyan_split.pdf&w=1600\"}"
  "MARP0|12|MARP0_OK: deck=true overflow=true diag=true"
  "MARP1|10|MARP1_OK: true"
  "MARP2|12|MARP2_OK: true"
  "MARP3|14|MARP3_OK: true"
  "MARP4|14|MARP4_OK: true"
  "MARP5|22|MARP5_OK: true"
  "MARP6|14|MARP6_OK: true"
  "MARP7|14|MARP7_OK: true"
  "MARP8|14|MARP8_OK: true"
  "MARP9|12|MARP9_OK: true"
  "MARP10|12|MARP10_OK: true"
  "MARP11|12|MARP11_OK: true"
  "MARP12|8|MARP12_OK: true"
  "MARP13|10|MARP13_OK: true"
  "MARP14|10|MARP14_OK: true"
  "MARP15|12|MARP15_OK: true"
  "MARP16|10|MARP16_OK: true"
  "MARP17|12|MARP17_OK: true"
  "MARP18|8|MARP18_OK: true"
  "MARP19|8|MARP19_OK: true"
  "MARP20|8|MARP20_OK: true"
  "MARP21|8|MARP21_OK: true"
  "MARP22|10|MARP22_OK: true"
  "MARP23|8|MARP23_OK: true"
  "MARP24|8|MARP24_OK: true"
  "MARP25|10|MARP25_OK: true"
  "ANIM2|16|ANIM2_OK: true"
  "HUDNAV|24|HUDNAV_OK: true"
  "VSLIDE|12|VSLIDE_OK: true"
  "FRAGPDF|20|FRAGPDF_OK: true"
  "HIDDEN|15|HIDDEN_OK: true"
  "INPUTSTABLE|15|INPUTSTABLE_OK: true"
  "INPUTP2|16|INPUTP2_OK: true"
  "HUDNOTETYPE|18|HUDNOTETYPE_OK: true"
  "FRAGTRANSFORM|12|FRAGTRANSFORM_OK: true"
  "HUDPRESET|12|HUDPRESET_OK: true"
)

for entry in "${PROBES[@]}"; do
  IFS='|' read -r name tmo expected <<< "$entry"
  kill_app
  env "SD_SMOKE_$name=1" SD_FORCE_SINGLE=1 timeout "$tmo" "$BIN" > "$LOG_DIR/$name.log" 2>&1 || true
  if grep -qF "$expected" "$LOG_DIR/$name.log"; then
    record "$name" 1
  else
    record "$name" 0
  fi
done

echo "==> CLI export (html + notes)"
CLI_SRC="$LOG_DIR/cli_input.md"
CLI_OUT="$LOG_DIR/cli_out_$$"
python3 - "$CLI_SRC" <<'PYCLI'
import sys
open(sys.argv[1], 'w', encoding='utf-8').write("---\nheader: CLI Header\n---\n# CLI Slide\n\n<!-- 备注：CLI 备注 -->\n")
PYCLI
if "$BIN" export "$CLI_SRC" --format all --out "$CLI_OUT" > "$LOG_DIR/CLI.log" 2>&1 \
   && [ -s "$CLI_OUT/cli_input.html" ] \
   && grep -q "CLI Header" "$CLI_OUT/cli_input.html" \
   && grep -q "CLI 备注" "$CLI_OUT/cli_input-notes.txt"; then
  record "CLI (html+notes)" 1
else
  record "CLI (html+notes)" 0
  cat "$LOG_DIR/CLI.log" >&2
fi

echo "==> live phone remote (pair / rotate / auth)"
kill_app
env SD_SMOKE_P10SEC=1 SD_FORCE_SINGLE=1 timeout 14 "$BIN" > "$LOG_DIR/P10SEC.log" 2>&1 &
PROBE_PID=$!
sleep 4.6
TOKEN=$(curl -s --max-time 3 "http://127.0.0.1:18765/api/pair?code=123456" | python3 -c 'import sys,json;print(json.load(sys.stdin).get("token",""))' 2>/dev/null || true)
ROTATED=$(curl -s --max-time 3 -H "X-Muyan-Token: $TOKEN" "http://127.0.0.1:18765/api/rotate" | python3 -c 'import sys,json;print(json.load(sys.stdin).get("token",""))' 2>/dev/null || true)
OLD_CODE=$(curl -s -o /dev/null -w "%{http_code}" --max-time 3 -H "X-Muyan-Token: $TOKEN" "http://127.0.0.1:18765/api/state" 2>/dev/null || echo 000)
NEW_CODE=$(curl -s -o /dev/null -w "%{http_code}" --max-time 3 -H "X-Muyan-Token: $ROTATED" "http://127.0.0.1:18765/api/state" 2>/dev/null || echo 000)
QUERY_CODE=$(curl -s -o /dev/null -w "%{http_code}" --max-time 3 "http://127.0.0.1:18765/api/state?t=$ROTATED" 2>/dev/null || echo 000)
kill "$PROBE_PID" 2>/dev/null || true
sleep 0.4
kill_app
if [ "${#TOKEN}" = "32" ] && [ "${#ROTATED}" = "32" ] && [ "$TOKEN" != "$ROTATED" ] && [ "$OLD_CODE" = "401" ] && [ "$NEW_CODE" = "200" ] && [ "$QUERY_CODE" = "401" ]; then
  record "REMOTE_LIVE (pair/rotate/401/200)" 1
else
  record "REMOTE_LIVE (pair/rotate/401/200)" 0
  echo "    token=${#TOKEN} rotated=${#ROTATED} old=$OLD_CODE new=$NEW_CODE query=$QUERY_CODE" >&2
fi

echo
echo "===== regression summary: PASS=$PASS FAIL=$FAIL ====="
if [ "$FAIL" != "0" ]; then
  echo "failed:$FAILED_NAMES"
  echo "logs: $LOG_DIR"
  exit 1
fi
echo "all checks passed · logs: $LOG_DIR"
exit 0
