# Roadmap

- v0.1.0 (this release): NMEA framing, reassembly, typed decoders for
  messages 1-27, AUnit suite (49 checks), three examples, SPARK Silver,
  Alire crate with `spark_bits` dependency.
- v0.2.0 (this release): DAC/FID-structured interpretation for the
  common type 6/8 subtypes (DAC 1, DAC 200, DAC 235/250); AUnit suite
  (52 checks) with structured 6/8 goldens and live-corpus unknown
  triples; SPARK Silver clean.
- v0.3.0 (planned): remaining DAC/FID subtypes (FI 14/32 tidal,
  FI 23 area, FI 25 DCI-289, FI 28 route, FI 30 text, FI 15 ext-static,
  T8 FI 21/22, FI 17 VTS); 24A/24B cross-message name resolution
  (opt-in stateful assembler); overlong-frame corpus tests from a
  live feed.
- v1.0.0: stabilized API, Alire index publication.

Non-goals (v1): RF demodulation, serial-port / network I/O, encoders,
transmitter-side slot management, ECDIS rendering.
