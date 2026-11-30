# SPECIFICATION — ais_spot v0.1.0

Authoritative behavioral contract. `DESIGN.md` explains why; this file says what.

## 1. Scope

Decode-only AIS library over NMEA AIVDM/AIVDO, ITU-R M.1371 messages
1-27. Root package `Ais_Spot`, crate/GPR `ais_spot`, dependency
`spark_bits` (git pin). No encoders, no I/O, no state across messages
beyond one pending reassembly group.

## 2. NMEA layer (`Ais_Spot.Nmea.Parse_Line`)

- Accepts lines starting with `!` or `$`, talker `AIVDM` / `AIVDO`,
  at most 82 content characters (plus one CR/LF pair, stripped).
- Seven comma fields: total 1-9, num 1-9 with num <= total, seq empty
  or 0-9, channel empty or 0-9/A-Z, payload 1-62 chars, fill 0-5.
- Checksum is the XOR of body bytes, two hex digits after `*`; mismatch
  is `Bad_Checksum`, framing violations are `Bad_Sentence`.
- Empty seq decodes to 0. Payload characters are not validated here
  (armor errors surface as `Bad_Char` in the decoder).

## 3. Reassembly (`Ais_Spot.Reassemble.Feed`)

- Total = 1 completes immediately (and supersedes any pending group).
- Multi-sentence groups require num = 1 first, then 2..total in order,
  with identical talker, channel, seq, and total; non-last sentences
  must carry fill 0. Violations are `Bad_Reassembly` and discard the
  partial group. Output is 1-558 payload chars plus fill bits.

## 4. Payload decode (`Ais_Spot.Decode.Parse_Message`)

- 6-bit armor per chars 48-87 → 0-39, 96-119 → 40-63, else `Bad_Char`.
- Bit count = chars × 6 − fill; fewer than 38 bits is `Truncated`.
- Header: message id 6 bits (1-27 else `Unsupported`), repeat 2,
  MMSI 30.
- Per-message accepted bit lengths (anything else is `Bad_Length`):

| Msg | Lengths | Notes |
|---|---|---|
| 1, 2, 3 | 163-168 | radio partial below 168 (`Radio_Valid = False`) |
| 4, 11 | 168 | — |
| 5 | 422, 423, 424 | dte iff ≥ 423, spare iff 424 |
| 6 | 88-1008 | dac 10, fid 6, raw data |
| 7, 13 | 72, 104, 136, 168 | 1-4 × (mmsi 30, seqno 2) |
| 8 | 56-1008 | dac 10, fid 6, raw data |
| 9 | 168 | radio 20 bits |
| 10 | 72 | — |
| 12 | 72-1008 | text length multiple of 6, ≤ 156 chars |
| 14 | 40-1008 | text length multiple of 6, ≤ 161 chars |
| 15 | 88, 110, 112, 158, 160 | station-2 iff ≥ 158 |
| 16 | 96, 144 | second station iff 144 |
| 17 | 80-816 | raw data ≤ 736 bits |
| 18 | 168 | radio 20 bits |
| 19 | 312 | — |
| 20 | 72, 102, 132, 160 | 1-4 stations, 2-bit pad below 160 |
| 21 | 272-368 | 20-char name + 6-bit-multiple extension ≤ 36 |
| 22 | 168 | area or addressed (sub-cursor), 23-bit tail spare |
| 23 | 160 | txrx 2 bits |
| 24 | 160, 168 | part 0 = A (name), part 1 = B (168 only) |
| 25 | 40-168 | dest/app/data per flags |
| 26 | 60-1064 | dest/app/data per flags + 20-bit radio at end |
| 27 | 96-168 | first 96 bits decode, tail ignored |

- Every typed message consumes its bits exactly (postcondition
  `Cur.Pos = Real_Bits`, except type 27 which stops at 96).
- Text: 6-bit Table 47, storage stops at `@`, trailing spaces trimmed.
- Signed fields use two's complement; units are 1/10000 minute
  (lon/lat), 1/10 minute (types 22/23/27 area fields), 1/10 knot
  (speed), 1/10 degree (course).
- Unavailable markers are exposed raw (SOG 1023, lon 181°, lat 91°,
  COG 3600, heading 511, timestamp 60).

## 5. Errors

`Error_Kind`: None, Truncated, Bad_Char, Bad_Checksum, Bad_Sentence,
Bad_Reassembly, Bad_Length, Unsupported. `Parse_Message` is a function
returning a `Decoded_Message` whose `Status` field carries the error
(returning by value lets the discriminant be fixed at construction, so
no discriminant check is needed). On error the result is Kind 1 and
zeroed; check `Status` before reading Kind-specific components. No
exceptions on any API path.

## 6. Verification

`alr build`, `alr test` (AUnit: 52 checks — NMEA, reassembly, one
vector per type 1-27, DAC/FID-structured 6/8 goldens, live-corpus
unknown triples), `examples.gpr`,
`gnatprove --mode=silver --level=2 --checks-as-errors=on` with zero
unproved checks.

## 7. Public API stability

`Ais_Spot`, `Ais_Spot.Nmea`, `Ais_Spot.Reassemble`, `Ais_Spot.Text`,
`Ais_Spot.Decode` and their record layouts are the SemVer-covered
surface. Adding message detail is MINOR; changing accepted lengths or
record shapes is MAJOR.
