#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# 1-command runnable demo, positive verification & mandatory negative-control suite for omega-trace v1.0.
set -eu

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
sh "$ROOT/scripts/build.sh"

BIN="$ROOT/build/omega-trace"
COL="$ROOT/build/omega-trace-collider"
VER="$ROOT/build/omsc01-verify"

echo ""
echo "=== [1/4] Built-in 8/8 Self-Test ==="
"$BIN" --self-test

echo ""
echo "=== [2/4] Live Unix-Pipe Production Failure Demos ==="

echo "--- (a) Real coupled per-request bug (COUPLED_BUG, CAUSE=A->B) ---"
out="$("$BIN" --gen-demo coupled | "$BIN")"
printf '%s\n' "$out"
printf '%s\n' "$out" | grep -q "VERDICT=COUPLED_BUG CAUSE=A->B" || { echo "FAIL: coupled demo" >&2; exit 1; }

echo "--- (b) Smooth load ramp de-confounded by k=16 local shuffle (SHARED_LOAD_SPIKE, 0 false blowup) ---"
out="$("$BIN" --gen-demo ramp | "$BIN")"
printf '%s\n' "$out"
printf '%s\n' "$out" | grep -q "blowup_permille=0" || { echo "FAIL: ramp blowup != 0" >&2; exit 1; }
printf '%s\n' "$out" | grep -q "VERDICT=SHARED_LOAD_SPIKE" || { echo "FAIL: ramp verdict" >&2; exit 1; }

echo "--- (c) Dropped downstream responses aligned by req_id + DROP=3 ---"
out="$("$BIN" --gen-demo drop | "$BIN")"
printf '%s\n' "$out"
printf '%s\n' "$out" | grep -q "drops=8" || { echo "FAIL: drop count" >&2; exit 1; }
printf '%s\n' "$out" | grep -q "VERDICT=COUPLED_BUG" || { echo "FAIL: drop verdict" >&2; exit 1; }

echo "--- (d) Bidirectional retry storm oriented by op 14 micro-hold ---"
out="$("$BIN" --gen-demo retry | "$BIN")"
printf '%s\n' "$out"
printf '%s\n' "$out" | grep -q "CAUSE=A->B(OP14)" || { echo "FAIL: op14 orientation" >&2; exit 1; }

echo "--- (e) Passive cache-key collision -> 2-line Minimal Distinguishing Continuation (MDC) ---"
out="$("$BIN" --gen-demo mdc | "$BIN")"
printf '%s\n' "$out"
printf '%s\n' "$out" | grep -q "MDC_CACHE_BUG key=0xdeadbeef" || { echo "FAIL: mdc capture" >&2; exit 1; }
printf '%s\n' "$out" | grep -q "MDC_REPRO     key=0xdeadbeef" || { echo "FAIL: mdc repro" >&2; exit 1; }

echo "--- (f) 4 jobs competing for 3 worker/GPU slots -> minimal Hall bottleneck witness ---"
out="$("$BIN" --gen-demo hall | "$BIN")"
printf '%s\n' "$out"
printf '%s\n' "$out" | grep -q "HALL_BOTTLENECK jobs=4 > slots=3 mask=0x00000007" || { echo "FAIL: hall witness" >&2; exit 1; }

echo "--- (g) 3-node concurrency deadlock cycle (101->103->102->101) -> hard exit 4 ---"
set +e
out="$("$BIN" --gen-demo cycle | "$BIN")"
cyc_rc=$?
set -e
printf '%s (exit=%d)\n' "$out" "$cyc_rc"
[ "$cyc_rc" -eq 4 ] || { echo "FAIL: deadlock cycle did not exit 4 (got $cyc_rc)" >&2; exit 1; }
printf '%s\n' "$out" | grep -q "DEADLOCK_CYCLE hop=101" || { echo "FAIL: deadlock hop" >&2; exit 1; }

echo ""
echo "=== [3/4] Mandatory Negative Controls (Silent Pipes, Truncation & 1-Bit Tamper) ==="

set +e
"$BIN" < /dev/null >/dev/null
rc_empty=$?
/usr/bin/true | "$BIN" >/dev/null
rc_true=$?
set -e
[ "$rc_empty" -eq 4 ] || { echo "FAIL: empty pipe returned $rc_empty (want 4)" >&2; exit 1; }
[ "$rc_true" -eq 4 ]  || { echo "FAIL: /usr/bin/true stub returned $rc_true (want 4)" >&2; exit 1; }
echo "  neg_ctrl_empty_pipe     PASS (rc=4)"
echo "  neg_ctrl_stub_true_pipe PASS (rc=4)"

"$BIN" --gen-demo coupled > "$ROOT/build/sample_coupled.omtr"
sz="$(wc -c < "$ROOT/build/sample_coupled.omtr" | tr -d ' ')"
dd if="$ROOT/build/sample_coupled.omtr" of="$ROOT/build/sample_trunc.omtr" bs=1 count="$((sz - 12))" 2>/dev/null
set +e
"$BIN" < "$ROOT/build/sample_trunc.omtr" >/dev/null
rc_trunc=$?
set -e
[ "$rc_trunc" -eq 4 ] || { echo "FAIL: truncated stream returned $rc_trunc (want 4)" >&2; exit 1; }
echo "  neg_ctrl_truncated_wire PASS (rc=4)"

cp "$ROOT/build/sample_coupled.omtr" "$ROOT/build/sample_tamper.omtr"
printf '\377' | dd of="$ROOT/build/sample_tamper.omtr" bs=1 seek=40 count=1 conv=notrunc 2>/dev/null
set +e
"$BIN" < "$ROOT/build/sample_tamper.omtr" >/dev/null
rc_tamper=$?
set -e
[ "$rc_tamper" -eq 4 ] || { echo "FAIL: 1-byte tampered wire returned $rc_tamper (want 4)" >&2; exit 1; }
echo "  neg_ctrl_tampered_mac   PASS (rc=4)"
rm -f "$ROOT/build/sample_coupled.omtr" "$ROOT/build/sample_trunc.omtr" "$ROOT/build/sample_tamper.omtr"

echo ""
echo "=== [4/4] 65,536-Request Collider & 672-Byte OMSC01 Capsule + Tamper Control ==="
"$COL" < /dev/null
printf 'CAPS' | "$COL" > "$ROOT/build/omega_trace.omp"
{ printf 'VERI'; cat "$ROOT/build/omega_trace.omp"; } | "$VER"
cap_sha="$(shasum -a 256 "$ROOT/build/omega_trace.omp" | awk '{print $1}')"
echo "  capsule_sha256=$cap_sha"
[ "$cap_sha" = "3086342a77d25c9e9b3e8c62cfaedcb9cb4bfdc947a87fa502f6f1c965053c2a" ] || {
  echo "FAIL: capsule SHA-256 mismatch: $cap_sha" >&2
  exit 1
}

cp "$ROOT/build/omega_trace.omp" "$ROOT/build/omega_trace_tampered.omp"
printf '\377' | dd of="$ROOT/build/omega_trace_tampered.omp" bs=1 seek=192 count=1 conv=notrunc 2>/dev/null
set +e
{ printf 'VERI'; cat "$ROOT/build/omega_trace_tampered.omp"; } | "$VER" >/dev/null 2>&1
rc_cap_tamper=$?
set -e
rm -f "$ROOT/build/omega_trace_tampered.omp"
[ "$rc_cap_tamper" -eq 61 ] || { echo "FAIL: tampered capsule returned $rc_cap_tamper (want 61)" >&2; exit 1; }
echo "  neg_ctrl_capsule_tamper PASS (rc=61)"

echo ""
echo "OMEGA_TRACE_FULL_DEMO_AND_GATE: PASS"
