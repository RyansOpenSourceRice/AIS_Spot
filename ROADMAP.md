# Roadmap

- v0.1.0 (this release): NMEA framing, reassembly, typed decoders for
  messages 1-27, AUnit suite (48 checks), three examples, SPARK Silver,
  Alire crate with `spark_bits` dependency.
- v0.2.0 (planned): DAC/FID-structured interpretation for the common
  type 6/8 subtypes (IMO 236/289, inland); 24A/24B cross-message name
  resolution (opt-in stateful assembler); overlong-frame corpus tests
  from a live feed.
- v1.0.0: stabilized API, Alire index publication.

Non-goals (v1): RF demodulation, serial-port / network I/O, encoders,
transmitter-side slot management, ECDIS rendering.
