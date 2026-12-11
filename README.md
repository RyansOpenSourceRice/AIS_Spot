# AIS_Spot

[![License](https://img.shields.io/badge/license-Apache--2.0-blue?style=flat-square)](LICENSE)
[![Language](https://img.shields.io/badge/language-Ada_2022-blue?style=flat-square)](https://ada-lang.com)
[![SPARK](https://img.shields.io/badge/SPARK-Silver-green?style=flat-square)](https://www.adacore.com/about-spark)
[![Alire](https://img.shields.io/badge/Alire-ais__spot-blue?style=flat-square)](https://alire.ada.dev)
[![CI](https://img.shields.io/badge/CI-GitHub_Actions-green?style=flat-square)](.github/workflows/ci.yml)

Independent Ada/SPARK decoder for AIS over NMEA AIVDM/AIVDO (ITU-R M.1371 messages 1-27, 6-bit armor via spark-bits) — fail-closed, multi-sentence reassembly. Unofficial implementation; no affiliation with ITU, IEC, or NMEA authors.

Feed it NMEA lines, get typed vessel data — position reports, voyage data, Class B, aids to navigation, safety text, and the rest of messages 1-27. Malformed input never raises and never misdecodes: short frames, bad checksums, bad armor, and out-of-order groups all return an error code.

```ada
with Ais_Spot.Decode; use Ais_Spot.Decode;

Msg : constant Decoded_Message := Parse_Message (Payload, Fill);
begin
   if Msg.Status = None and then Msg.Kind = 1 then
      --  Msg.Pos.Speed, Msg.Pos.Lon, Msg.Pos.Lat, ...
   end if;
```

## What it does

- NMEA 0183 framing for `!AIVDM` / `!AIVDO` with XOR checksum verification.
- Multi-sentence reassembly (type 5 voyage data and friends), keyed on talker, channel, sequence id, and sentence numbers.
- Typed decoders for all 27 message types (position, static/voyage, Class B, AtoN, safety text, binary, channel management, long-range, ...).
- Structured DAC/FID decoding for the IMO236/IMO289/Inland type 6/8 set: DCI, persons, clearance, berthing, tidal windows, area notices, routes, text descriptions, met/hydro, VTS targets, weather from ship, and the inland static/water/EMMA messages. Unknown triples stay raw.
- `Ais_Spot.Static_Cache`: optional fixed-size cache that joins type 24A names with type 24B callsigns/dimensions for the same MMSI.
- 6-bit armor, text, and binary payload handling on top of [spark-bits](https://github.com/RyansOpenSourceRice/spark-bits) — fail-closed, no exceptions.

## What it does not do

- No RF demodulation, no serial-port I/O, no network clients — it starts at NMEA lines.
- Not every vendor/regional DAC-FID pair is interpreted; unknown triples remain envelope-only (`Structured = False`) with the raw bits exposed.
- Not affiliated with ITU, IEC, or NMEA; field maps follow ITU-R M.1371 as documented in the open AIVDM reference and gpsd's decoder offsets.

## Static-data cache

```ada
with Ais_Spot.Static_Cache; use Ais_Spot.Static_Cache;

Cache : Cache;
Info  : Static_Info;
--  Feed every decoded message; 24A/24B may arrive in either order.
Observe (Cache, Msg);
Info := Lookup (Cache, Msg.MMSI);
--  Info.Name (1 .. Info.Name_Len), Info.Callsign, Info.Ship_Type, ...
```

See [SPECIFICATION.md](SPECIFICATION.md) for the contract, [DESIGN.md](DESIGN.md) for the rationale, and [examples/](examples/) for three small programs.
