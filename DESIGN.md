# DESIGN — ais_spot

## Why this shape

- One child package per layer (Nmea / Reassemble / Text / Decode) so
  each unit stays small enough for Silver. The bit-cursor composition
  (offset arithmetic vs. length check at the boundary) lives in one
  place: the `Get_*` wrappers in `Ais_Spot.Decode`, which pair every
  `Spark_Bits.Cursor` read with a real-bits guard.
- Non-octet payloads are zero-padded to a fixed 419-byte buffer, and
  the padding is unreadable by construction: every read checks
  `N <= Real_Bits - Cur.Pos` before touching the cursor, whose own
  total covers the padded buffer. The prover sees simple linear
  arithmetic, not value bounds.
- Views point into the caller buffer (payload slices, fixed-size
  records): no heap, no secondary stack copies, no pointers — the
  prover's happy path.
- Single `Error_Kind` out-parameter (Result pattern) instead of
  exceptions: callers in tools/embedded contexts decide policy; the
  library never raises.
- Text stops at `@` and trims trailing spaces (gpsd-compatible); the
  vendor id in type 24B is derived from the raw 6-bit values because
  model/serial are carved out of its right-hand bits.
- Type 22 addressed mode is decoded through a 70-bit sub-cursor: the
  addressed flag sits after the region it controls, so the region is
  buffered first and interpreted once the flag is known.
- v0.3 structured subtypes consume element-sized records (93/88-bit
  tidal points, 87-bit sub-areas, 17-bit cargoes, 55-bit waypoints,
  122-bit VTS targets). Each parser requires every element it counts
  to be present in full; a short tail stays envelope-only instead of
  producing a truncated record. Area sub-areas use one flat record
  type (all shape fields, unused ones zero) so the array stays
  definite and provable; shape-specific field use is documented in
  `SPECIFICATION.md`.
- `Ais_Spot.Static_Cache` is a caller-owned value type, not global
  state: `Observe`/`Lookup` keep decoding stateless while enabling
  24A/24B joins. Round-robin replacement keeps the proof and the
  memory bound trivial compared with an LRU clock.
- Overlong live frames are a corpus contract, not an accident: real
  feed lines beyond a type's documented tolerance must return
  `Bad_Length` (types 15/16/20 at 168/168/186/162 bits), while the
  tolerated overlong forms (type 27 168, type 5 424) keep their full
  `Bit_Length`. Tests come from gpsd's `test/sample.aivdm`.

## Layout evidence (why these widths)

Field order and widths follow ITU-R M.1371 tables as documented in the
open AIVDM reference, cross-checked field-by-field against gpsd
`driver_ais.c` parse offsets (BSD-2-Clause; oracle only, no code taken).
Non-obvious resolutions, all enforced by exact-consumption posts:

- Type 7/13 units are packed `(MMSI 30, seqno 2)` with one leading
  spare — totals {72, 104, 136, 168}.
- Type 15 accepts {88, 110, 112, 158, 160}: the 112-bit form is the
  standard's design error (should-have-been 4-bit spare).
- Type 16 accepts {96, 144} (4-bit pad on the single-station form).
- Type 18 radio status is 20 bits (not 19 as in Class A).
- Type 20 accepts {72, 102, 132, 160} with a 2-bit trailing spare on
  1-3 reservation forms.
- Type 22 addressed mode carries two 5-bit gaps (99-103 and 134-138,
  0-based) around the two destination MMSIs.
- Type 23 Tx/Rx mode is 2 bits (proved by offset contiguity: spare ends
  at 143, interval starts at 146).
- Type 24B vendor/model/serial overlap is derived, not re-read.
- Type 27 tolerates overlong 168-bit frames (decodes the first 96).
- Types 1/2/3 accept 163-168 bits (radio partial, flagged
  `Radio_Valid`); type 5 accepts 422/423/424 (dte/spare presence).

Deviations from gpsd behavior (deliberate, fail-closed): 420/421-bit
type 5 (truncated character) rejected; non-multiples-of-6 trailing
bits rejected; type 24A only 160/168; type 26 data kept whole (no
72/104-bit cap) in a 128-byte buffer.

## Rejected alternatives

- Encoder API in v0.1. Rejected: decoding untrusted input is the
  safety-critical direction; encoding is roadmap.
- DAC/FID-structured type 6/8 interpretation in v0.1. Rejected: the
  subtype tables are a second project-sized surface; raw bits plus
  dac/fid is the honest v0.1 contract.
- Stateful 24A/24B name joining in the decoder itself. Rejected for
  `Decode` (keeps decoding stateless and the proof small); delivered
  in v0.3 as the opt-in, caller-owned `Ais_Spot.Static_Cache`.
- Accepting gpsd's overlapping type-7 seqno offsets. Rejected: the
  packed reading matches the documented totals exactly.

## Root-manifest note (budgets)

Required root files (§29: README, CHANGELOG, ROADMAP, MAINTAINERS,
GOVERNANCE, CITATION, DESIGN, SPECIFICATION, SECURITY, AGENTS,
renovate.json, .pre-commit-config.yaml, THIRD_PARTY_NOTICES, LICENSE)
plus crate files (alire.toml, .gpr, .gitignore) intentionally exceed
the soft "8 files" budget; grouping them into `docs/` would break the
required discovery paths, so overflow is kept and documented here.
Root dirs: src, tests, examples, scripts, .github, config (generated) —
within budget.

## Verification story

Build (`alr build`) → AUnit suite (`alr test`, 61 checks, one vector
per message type 1-27 from an independent Python oracle plus
v0.3 subtype, live-corpus and overlong-frame goldens) → examples
(`examples.gpr`: single, voyage, stream) → `gnatprove --mode=silver
--level=2` (zero unproved checks; 1707 checks at v0.3.0).

## Scanner coverage (§9/§29 — documented skips)

- `pre-commit` job: Betterleaks + Codespell + hygiene via the checked-in
  `.pre-commit-config.yaml` (same file locally and in CI; no parallel jobs).
- `sast` job: OpenGrep over the non-Ada surfaces (scripts, workflows,
  docs). Ada sources are outside OpenGrep's rule coverage; their static
  assurance is GNATprove Silver in `build-test-prove`.
- `container`/Trivy: skipped — the repo ships no container image
  (no Dockerfile/Containerfile/Helm chart).
- `dynamic`/Nyx: skipped — non-runtime library; no probeable service to boot.
- `reliability`/Plumbline: skipped — no LLM/agent code in the repo.
