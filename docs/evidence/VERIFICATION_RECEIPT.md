# `omega-trace` v1.0 Cross-Platform Verification Receipt

- **Date:** `2026-12-07`
- **Pure-Omega Purity:** `100%` pure seeded `OM-2` (`zero` C, `zero` `gcc`, `zero` `libc`, `zero` dynamic libraries, `zero` runtime Python/Node).
- **Published Paper DOI:** [`10.5281/zenodo.24730118`](https://zenodo.org/records/24730118)

## 1. Cross-Node Build & Bit-Exact Parity

| Host | OS / Arch | `omega-trace` Binary Size | `omega-trace-collider` Elapsed | `omega_trace.omp` SHA-256 (`672 B`) |
|---|---|---:|---:|---|
| **Apple Silicon MacBook** | `Darwin arm64` (Mach-O, ad-hoc signed) | `83,952 B` | `136 us` | `3086342a77d25c9e9b3e8c62cfaedcb9cb4bfdc947a87fa502f6f1c965053c2a` |
| **DGX Spark Grace** | `Linux aarch64` (static ELF, `ldd: not a dynamic executable`) | `32,584 B` | `174 us` | `3086342a77d25c9e9b3e8c62cfaedcb9cb4bfdc947a87fa502f6f1c965053c2a` |

### Binary `OMTR01` Demo Stream Parity (Byte-for-Byte Identical on MacBook & Spark)

| Demo Mode | Stream SHA-256 (MacBook = Spark) | CLI Verdict |
|---|---|---|
| `coupled` | `10d7dded45ff835a6d0a33cd9df94671fca58e469cf8a0a5f1a6efc7fd64704f` | `VERDICT=COUPLED_BUG CAUSE=A->B` (`blowup_permille=761`) |
| `ramp` | `dc81cb092e60afb58912f12bf5e9d823952527e6a94e47b97da354af3cd946a0` | `VERDICT=SHARED_LOAD_SPIKE CAUSE=A->B` (`blowup_permille=0`) |
| `drop` | `47eb10d90d950457d40e6f83e2a667186495bcc7ff8520c2c03cce4115e9d817` | `drops=8`, `VERDICT=COUPLED_BUG CAUSE=A->B` (`blowup_permille=761`) |
| `retry` | `8aeb581378ae6abbe3f733af6667cc4c45d2a8d6359482fe4ea03e26a52b4be1` | `VERDICT=COUPLED_BUG CAUSE=A->B(OP14)` (`blowup_permille=666`) |
| `mdc` | `085352d3079150e445702f0d2d9b7baa095d782528e32fb6d9613068d5348ffc` | `MDC_CACHE_BUG key=0xdeadbeef state_a=11->cont=1` / `state_b=22->cont=2` |
| `cycle` | `f4364497678245101099987524398193332a2099bb266cfffa74d994f3e4fa53` | `DEADLOCK_CYCLE hop=101` (`exit=4`) |
| `hall` | `7c21bd4419dfda40d7fe8481696f1d43f747fb2d559ce8eef76cc1671efaf49f` | `HALL_BOTTLENECK jobs=4 > slots=3 mask=0x00000007` |

## 2. Mandatory Negative Controls (All Refused Fail-Closed)

- `neg_ctrl_empty_pipe` (`</dev/null`): `rc=4` (`PASS`)
- `neg_ctrl_stub_true_pipe` (`/usr/bin/true | omega-trace`): `rc=4` (`PASS`)
- `neg_ctrl_truncated_wire` (12 bytes stripped before `OMTRED`): `rc=4` (`PASS`)
- `neg_ctrl_tampered_mac` (1 byte flipped at offset 40): `rc=4` (`PASS`)
- `neg_ctrl_deadlock_cycle` (3-node `parent_seq` cycle `101->103->102->101`): `rc=4` (`PASS`)
- `neg_ctrl_capsule_tamper` (1 byte flipped in `omega_trace.omp` at offset 192): `rc=61` (`PASS`)

## 3. `omega-inspector scan --strict` Audit (`3/3 CLEAN`)

- `src/omega_trace.om`: `rc=0`, `verdict=CLEAN`, `functions=61`, `max_regs=11`, `zeon_retry_trap=0`, `unbounded_while=0`, `nested_new=0`, `call_cycles=0`
- `src/omega_trace_collider.om`: `rc=0`, `verdict=CLEAN`, `functions=25`, `max_regs=15`, `zeon_retry_trap=0`, `unbounded_while=0`, `nested_new=0`, `call_cycles=0`
- `src/omsc01_verify.om`: `rc=0`, `verdict=CLEAN`, `functions=28`, `max_regs=11`, `zeon_retry_trap=0`, `unbounded_while=0`, `nested_new=0`, `call_cycles=0`
- `omega-inspector verify-capsule build/omega_trace.omp`: `rc=0`, `verdict=PASS`, `omh08_x0=0x3f56edb5d12bb7f0`, `root_digest=0x46c997a256a2555f`

## 4. Lean 4 Formal Proof Hygiene (`proofs/OmegaTraceProofs.lean`)

Verified with `lean -DwarningAsError=true proofs/OmegaTraceProofs.lean` on both Apple Silicon macOS (`Lean 4.32.2`, `rc=0`) and DGX Spark Linux AArch64 (`Lean 4.36.0`, `rc=0`):

- **Broken-model negative controls (`negative_controls: PASS`, `4/4` `broken_model_controls` refuted):** `neg_ctrl_global_shuffle_fakes_ramp_mismatch`, `neg_ctrl_positional_stream_shifts_on_drop`, `neg_ctrl_unguarded_pipe_accepts_empty_stream`, `neg_ctrl_wait_cycle_3_violates_irreflexivity`.
- **`#print axioms` hygiene:** `0 sorry`, `0 native_decide`, axioms strictly subset of `[propext, Classical.choice, Quot.sound]` (`4/14` axiom-free `[]`).

```yaml
audit_metadata:
  schema_version: "2026-11-28"
  lean_proof:
    file: "proofs/OmegaTraceProofs.lean"
    lean_version: "4.36.0"
    theorems_total: 14
    theorems_proved: 14
    sorry_count: 0
    native_decide_count: 0
    axioms: [propext, Classical.choice, Quot.sound]
    broken_model_controls:
      - { name: "neg_ctrl_global_shuffle_fakes_ramp_mismatch", refuted: true }
      - { name: "neg_ctrl_positional_stream_shifts_on_drop", refuted: true }
      - { name: "neg_ctrl_unguarded_pipe_accepts_empty_stream", refuted: true }
      - { name: "neg_ctrl_wait_cycle_3_violates_irreflexivity", refuted: true }
```
