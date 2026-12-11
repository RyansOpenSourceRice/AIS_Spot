# SPECIFICATION — ais_spot v0.3.0

Authoritative behavioral contract. `DESIGN.md` explains why; this file says what.

## 1. Scope

Decode-only AIS library over NMEA AIVDM/AIVDO, ITU-R M.1371 messages
1-27. Root package `Ais_Spot`, crate/GPR `ais_spot`, dependency
`spark_bits` (git pin). No encoders, no I/O, no state across messages
beyond one pending reassembly group; the optional
`Ais_Spot.Static_Cache` package adds a caller-owned 24A/24B join
store (section 5), never implicit global state.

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

### 4.1 Structured type 6/8 subtypes

`B6`/`B8` always carry the raw envelope (`Dac`, `Fid`, `Data_Bits`,
`Data`). For the layouts below the envelope is additionally decoded
into `Detail` and `Structured = True`; every decoded element must be
present in full, otherwise the envelope stays raw (`Structured =
False`, `Detail.Kind = Sub6_None` / `Sub8_None`). Trailing spare bits
up to the next element boundary are skipped, never interpreted.

| Msg | DAC/FID | Layout | Accepted bits |
|---|---|---|---|
| 6 | 1/12 | DCI (IMO236) | 144, 360 |
| 6 | 1/14 | tidal window (IMO236, latitude first) | 190-376 |
| 6 | 1/16 | persons on board | 104, 289 |
| 6 | 1/18 | clearance time | 168-1008 |
| 6 | 1/20 | berthing | 360-1008 |
| 6 | 1/23 | area notice addressed | 230-1008 |
| 6 | 1/25 | DCI (IMO289) | 117-576 |
| 6 | 1/28 | route information addressed | 204-1008 |
| 6 | 1/30 | text description addressed | 104-1008 |
| 6 | 1/32 | tidal window (IMO289, longitude first) | 185-362 |
| 6 | 200/21 | ETA | 243-248 |
| 6 | 200/22 | RTA | 230-232 |
| 6 | 200/55 | persons (inland) | 168 |
| 6 | 235,250/10 | AtoN monitoring | 136 |
| 8 | 1/11 | met/hydro (IMO236) | 346-352 |
| 8 | 1/15 | extended ship static (IMO236) | 67-72 |
| 8 | 1/17 | VTS synthetic targets | 178-1008 |
| 8 | 1/19 | marine traffic signal | 258-1008 |
| 8 | 1/21 | weather from ship | 360 |
| 8 | 1/22 | area notice broadcast | 198-1008 |
| 8 | 1/31 | met/hydro (IMO289) | 368 |
| 8 | 200/10 | inland ship static | 168-424 |
| 8 | 200/23 | EMMA warning | 256 |
| 8 | 200/24 | water levels | 168 |
| 8 | 200/40 | signal station | 168 |

Element sizes: tidal IMO236 93 bits, tidal IMO289 88 bits, area
sub-area 87 bits (3-bit shape + 84-bit payload), DCI289 cargo 17
bits, route waypoint 55 bits, VTS target 122 bits. Counts are
`min(capacity, floor(available / element))`; capacities are 3 tidal
points, 10 sub-areas, 28 cargoes, 16 waypoints, 4 VTS targets.
Area sub-area shapes 0-2 (circle/rectangle/sector) expose scale,
signed lon/lat, precision and shape fields; 3-4 expose four
bearing/distance pairs; 5 exposes 14 characters of text; 6-7 and
out-of-range shapes are kept with `Shape` only. Weather FI 21
selects the non-WMO (`Sub8_Weather`) or WMO (`Sub8_WeatherWmo`)
record from bit 56. All values are raw AIS integers; the AIVDM
reference scaling notes apply to consumers.

## 5. Static-data cache (`Ais_Spot.Static_Cache`)

- `Max_Entries = 32`, fixed array, no heap. `Observe` ignores any
  message whose `Status /= None` or whose `Kind /= 24`.
- One entry per MMSI. A 24A (part 0) stores name; a 24B (part 1)
  stores callsign, ship type, dimensions, or the auxiliary
  mothership. Arrival order does not matter; a later part updates
  only its own fields and preserves the other part.
- Entries are appended until full, then replaced round-robin from
  `Next_Slot` (1, 2, ... 32, 1, ...). Replacement resets the entry
  before filling the new MMSI.
- `Lookup` returns the merged entry, or a default (`Present =
  False`) entry when absent; `Known` is its predicate. No
  exceptions and no hidden state outside the caller's `Cache`.

## 6. Errors

`Error_Kind`: None, Truncated, Bad_Char, Bad_Checksum, Bad_Sentence,
Bad_Reassembly, Bad_Length, Unsupported. `Parse_Message` is a function
returning a `Decoded_Message` whose `Status` field carries the error
(returning by value lets the discriminant be fixed at construction, so
no discriminant check is needed). On error the result is Kind 1 and
zeroed; check `Status` before reading Kind-specific components. No
exceptions on any API path.

## 7. Verification

`alr build`, `alr test` (AUnit: 61 checks — NMEA, reassembly, one
vector per type 1-27, DAC/FID-structured 6/8 goldens including the
v0.3 subtype set, live-corpus subtype and overlong-frame lines,
and the 24A/24B cache), `examples.gpr`,
`gnatprove --mode=silver --level=2 --checks-as-errors=on` with zero
unproved checks (1707 checks at this release).

## 8. Public API stability

`Ais_Spot`, `Ais_Spot.Nmea`, `Ais_Spot.Reassemble`, `Ais_Spot.Text`,
`Ais_Spot.Decode`, `Ais_Spot.Static_Cache` and their record layouts
are the SemVer-covered surface. Adding message detail is MINOR;
changing accepted lengths or record shapes is MAJOR.
