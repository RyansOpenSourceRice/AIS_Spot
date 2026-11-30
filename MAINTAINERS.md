# Maintainers

- Ryan (@RyansOpenSourceRice) — maintainer.

## Duties

- Keep `SPECIFICATION.md` authoritative; update `CHANGELOG.md` per release.
- Keep CI green: build + AUnit tests + `gnatprove --mode=silver` on `ubuntu-24.04`.
- Review PRs within 7 days; require green CI + spec-delta for API changes.

## Scope

`ais_spot` is an independent Ada/SPARK decoder for AIS over NMEA
AIVDM/AIVDO (ITU-R M.1371 messages 1-27). It starts at NMEA lines and
ends at typed message records.

## What this project does not do

- Does not touch RF, serial ports, or networks — NMEA lines in, records out.
- Does not interpret DAC/FID-structured type 6/8 payloads (raw bits exposed).
- Does not track vessels across messages — decoding is stateless per message
  (reassembly state covers one pending multi-sentence group only).
- Is not affiliated with ITU, IEC, or NMEA; does not implement any
  proprietary or paywalled specification.
