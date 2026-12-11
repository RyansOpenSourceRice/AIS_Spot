# Roadmap

- v0.1.0: NMEA framing, reassembly, typed decoders for messages 1-27,
  AUnit suite (49 checks), three examples, SPARK Silver, Alire crate
  with `spark_bits` dependency.
- v0.2.0: DAC/FID-structured interpretation for the common type 6/8
  subtypes (DAC 1, DAC 200, DAC 235/250), AUnit suite (52 checks) with
  structured 6/8 goldens and live-corpus unknown triples; SPARK Silver
  clean.
- v0.3.0 (this release): the remaining DAC/FID subtypes — DAC 1
  FI 14/32 tidal, FI 23 area notice addressed, FI 25 DCI IMO289,
  FI 28 route, FI 30 text, type 8 FI 15 extended static, FI 17 VTS,
  FI 21 weather from ship, FI 22 area notice broadcast; opt-in
  24A/24B name resolution (`Ais_Spot.Static_Cache`); overlong-frame
  corpus tests from a live feed (gpsd `test/sample.aivdm`); AUnit
  suite 61 checks, SPARK Silver clean (1707 checks).
- v1.0.0: stabilized API, Alire index publication.

Non-goals (v1): RF demodulation, serial-port / network I/O, encoders,
transmitter-side slot management, ECDIS rendering.
