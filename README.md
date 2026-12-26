<p align="center"><img src="assets/profile.jpg" width="240" alt="omega-trace emblem" /></p>

# `omega-trace`

**Catch silent concurrency deadlocks, dropped-response corruptions, cache-key collisions, and fake load-spike alerts with one 32.5 KB zero-dependency binary — no wall clocks, no C, no `libc`, no OpenTelemetry cluster required.**

Nothing here is for sale. There is no login, no email wall, no waitlist, no telemetry, and no cookies. Every `.om` source file, Lean 4 theorem, verification script, and cross-platform receipt is in this repository so you can rebuild and check every single claim offline in 30 seconds.

---

## What This Unlocks For You

Think of traditional distributed tracing like trying to reconstruct a multi-car pileup using dashboard clocks that are each set a few seconds apart — while half the witnesses forgot to hit "record" and silently returned `exit 0`. When traffic ramps up, naive correlation tools compare morning traffic against afternoon traffic and page on-call for phantom bugs; meanwhile, a real 3-service wait cycle or a silent cache-key collision slips right past.

`omega-trace` replaces wall-clock tracing with a **mechanical flight-data black box** compiled directly from pure seeded Omega (`OM-2`) to a **`32,584`-byte** static Linux AArch64 ELF (and native Apple Silicon Mach-O) with zero C, zero `gcc`, zero `libc`, and zero dynamic libraries:

1. **Zero silent pipe failures (`exit 4` fail-closed):** Every `OMTR01` stream opens with a 24-byte frozen calibration commitment and closes with a 24-byte `OMTRED` self-decoding cursor trailer + rolling 64-bit MAC. A `0`-byte pipe, `/usr/bin/true` stub, truncated capture, or 1-bit payload tamper halts immediately with **`exit 4`**.
2. **Real bugs vs. shared-load false alarms (`k=16` local derangement):** Instead of globally shuffling across a traffic ramp, `omega-trace` shuffles strictly within contiguous 16-request happens-before windows using the proved fixed-point-free permutation $\pi(i) = (5i + 3) \bmod 16$. On a 65,536-request smooth load ramp, naive global shuffling triggers **65,536 false mismatches**; `omega-trace` triggers **0** (`blowup_permille=0`), while catching real per-request coupled bugs immediately (`VERDICT=COUPLED_BUG`).
3. **Dropped downstream events never shift the stream (`DROP=3` causal join):** Joining responses by array position corrupts 16,383 out of 16,384 pairs after a single timeout drop. `omega-trace` joins strictly by `req_id` and encodes missing partners as explicit symbol `DROP=3`, preserving **16,384 / 16,384** aligned pairs.
4. **Orienting bidirectional retry storms (`op 14` micro-hold):** Clean causal trees orient directly from `parent_seq`; symmetric retry storms orient via interventional `op 14` micro-hold probe arms (`CAUSE=A->B(OP14)` vs `B->A(OP14)`).
5. **Passive cache-key bug repros (2-line MDC):** While streaming the exact same 24-byte records, `omega-trace` catches distinct underlying states colliding on one `cache_key_hash` with diverging next-step continuations and prints a 2-line **Minimal Distinguishing Continuation (`MDC_CACHE_BUG` / `MDC_REPRO`)**.
6. **Hard deadlock & scheduler capacity witnesses:** Directed `parent_seq` wait cycles halt with **`DEADLOCK_CYCLE` (`exit 4`)**, and worker/GPU slot bitmasks emit minimal **Hall bottleneck certificates** (`HALL_BOTTLENECK jobs=4 > slots=3 mask=0x00000007`).

---

## 30-Second Quickstart

### 1. Install `omc` (zero signing fees)

- **macOS (Apple Silicon) via Homebrew:**
  ```sh
  brew tap drakestapleton/omega https://interplane.io/drakestapleton/homebrew-omega.git
  brew install drakestapleton/omega/omc
  ```
- **Linux AArch64 (Ubuntu/Debian/DGX Spark/Raspberry Pi 5):**
  Build `seed/out/omc` directly from [`omega-mv`](https://interplane.io/drakestapleton/omega-mv) (`sh seed/omega-from-seed.sh`), or set `OMC=/path/to/omc`.
- **Windows 10/11:** Run Linux `omc` inside **WSL 2** (no native `.exe` is claimed).

### 2. Build and run the 1-command demo & negative-control gate

```sh
sh scripts/demo.sh
```

In under 1 second, `scripts/demo.sh` compiles all three pure-`OM-2` binaries, passes the built-in `8/8` self-test, runs all 7 live Unix-pipe failure demos (`coupled`, `ramp`, `drop`, `retry`, `mdc`, `hall`, `cycle`), enforces 5 mandatory fail-closed negative controls (`0`-byte pipe, `/usr/bin/true` stub, truncated stream, 1-byte MAC tamper, 1-byte `OMSC01` capsule tamper), and verifies the 672-byte `OMSC01` proof capsule bit-for-bit.

### 3. Pipe live `OMTR01` telemetry into `omega-trace`

```sh
# Built-in 8/8 self-test
./build/omega-trace --self-test

# Generate any synthetic OMTR01 stream and audit it over a Unix pipe
./build/omega-trace --gen-demo coupled | ./build/omega-trace
./build/omega-trace --gen-demo ramp    | ./build/omega-trace
./build/omega-trace --gen-demo mdc     | ./build/omega-trace
./build/omega-trace --gen-demo hall    | ./build/omega-trace
./build/omega-trace --gen-demo cycle   | ./build/omega-trace   # exits 4 on deadlock cycle!
```

---

## Wire Format (`OMTR01` — 24 Bytes, Clock-Free)

Every stream is `[24B OMTR01 header] + [N × 24B records] + [24B OMTRED trailer]` (little-endian):

| Section | Layout | Integrity / Semantics |
|---|---|---|
| **Header (24 B)** | `OMTR01` (6B) · `ver=1` (u16) · `calib_hash` (u64) · `record_count` (u32) · `slots` (u16) · `flags` (u16) | Rejects `calib_hash == 0` or `record_count == 0` (`exit 4`) |
| **Record (24 B)** | `req_id` · `hop_seq` · `parent_seq` · `bucket_xy` · `cache_key_hash` · `state_sym` (6 × u32) | Zero timestamps; encodes role (`0=A, 1=B, 2=deadlock, 3=hall`), `op 14` arm, outcome `{OK,SLOW,ERR,DROP}`, state & continuation |
| **Trailer (24 B)** | `OMTRED` (6B) · `flags` (u16) · `byte_cursor` (u64) · `rolling_mac64` (u64) | Enforces exact `24 + 24*N` cursor + 64-bit MAC (`exit 4` on truncation or 1-bit flip) |

---

## Verified Receipts & Formal Proofs

Full logs, checksums, and cross-node outputs live in [`docs/evidence/VERIFICATION_RECEIPT.md`](docs/evidence/VERIFICATION_RECEIPT.md) and [`docs/evidence/SHA256SUMS.txt`](docs/evidence/SHA256SUMS.txt).

| Check / Artifact | Measured Result | Scope / Oracle |
|---|---|---|
| **Static binary footprint** | **`32,584 B`** Linux AArch64 static ELF (`ldd: not a dynamic executable`); `83,952 B` macOS ARM64 Mach-O | `src/omega_trace.om` compiled with pure seeded `omc` |
| **Static `.om` hazard audit** | **`3/3 CLEAN` (`rc=0`)** across `omega_trace.om`, `omega_trace_collider.om`, `omsc01_verify.om` | `omega-inspector scan --strict --json` on MacBook & Spark |
| **Built-in self-test & live pipe demos** | **`8/8 PASS`** + **7/7 live pipe scenarios** (`coupled` `+761‰`, `ramp` `0‰`, `drop=8`, `op14`, `MDC 0xdeadbeef`, `Hall 4>3`, `cycle exit=4`) | `sh scripts/demo.sh` on MacBook & Spark |
| **Mandatory negative controls** | **5/5 rejected fail-closed**: `0`-byte (`rc=4`), `/usr/bin/true` (`rc=4`), truncated wire (`rc=4`), 1-byte MAC flip (`rc=4`), 1-byte capsule flip (`rc=61`) | `sh scripts/demo.sh` |
| **65,536-request collider & `OMSC01` capsule** | `0` local vs `65,536` global ramp mismatches; `16,384/16,384` DROP-aligned vs `16,383` positional shifts; capsule SHA-256 `3086342a...53c2a` (`x0=0x3f56edb5d12bb7f0`) | **Bit-exact** on Apple Silicon MacBook & DGX Spark (`136 us` / `174 us`) |
| **Bit-exact binary stream parity** | **7/7 generated `OMTR01` demo streams** match SHA-256 byte-for-byte across macOS ARM64 and Linux AArch64 | `shasum -a 256` on MacBook & Spark |
| **Lean 4 formal proof pack** | **`14/14` theorems** (`10` positive + `4/4` broken-model negative controls refuted), `0 sorry`, `0 native_decide`, `axioms: [propext, Classical.choice, Quot.sound]` (`4/14` axiom-free `[]`) | `lean -DwarningAsError=true proofs/OmegaTraceProofs.lean` (Lean 4.32.2 & 4.36.0) |
| **Published OMSC01 Paper** | DOI [`10.5281/zenodo.24730118`](https://zenodo.org/records/24730118) | Zenodo v1.0.1 |

Verify the Lean 4 proofs locally:

```sh
lean -DwarningAsError=true proofs/OmegaTraceProofs.lean
```

Verify tracked artifact hashes from the repository root:

```sh
shasum -a 256 -c docs/evidence/SHA256SUMS.txt
```

---

## Verify It Yourself Today vs. What Is NOT Built Yet

| Verified Offline Today | What Is NOT Built Yet (Honest Boundaries) |
|---|---|
| Pure-`OM-2` CLI (`32,584 B` Linux AArch64 ELF, `83,952 B` macOS ARM64 Mach-O), zero C/GCC/`libc` | No native Windows `.exe` (use WSL 2 on Windows) |
| Batch stdin analysis up to `2,048` `OMTR01` records / `1,024` distinct `req_id`s / `256` deadlock graph nodes / `32` Hall jobs per invocation | No unbounded streaming daemon, disk ring buffer, or OpenTelemetry (OTLP/gRPC/JSON) ingestion adapter in this standalone v1.0 CLI |
| Fail-closed `OMTR01`/`OMTRED` 64-bit integrity MAC + cursor check (`exit 4`) | Rolling 64-bit integrity MAC detects accidental truncation/corruption and stub pipes; it is **not** a keyed cryptographic MAC (HMAC-SHA-256) against an active network attacker |
| `proofs/OmegaTraceProofs.lean`: 14 Lean 4 theorems on mathematical models (`k=16` bijection/derangement, `DROP` join, MDC refutation, Hall 4>3, cursor floor, `op 14`, 4 broken-model controls) | Lean 4 proves the mathematical models, not formal compiler-equivalence from `src/omega_trace.om` down to AArch64 machine code (tested empirically via `demo.sh` and cross-node parity) |

---

## Repositories & License

- **Canonical Forge (Interplane):** `https://interplane.io/drakestapleton/omega-trace.git`
- **Public Mirror (GitHub):** `https://github.com/drakestapleton/omega-trace`
- **License:** [MIT License](LICENSE) for first-party software and bundled documentation — see [`NOTICE`](NOTICE).
