# Governance

`ais_spot` is free and open source software with **no premium tier**.
Everyone gets the full decoder under the same license.

## Goals

- A correct, fail-closed Ada/SPARK decoder for AIS over NMEA AIVDM/AIVDO
  that other projects can depend on.
- Proof-backed assurance (SPARK Silver) plus vector tests, kept green in CI.

## Values

- Correctness over coverage: reject what cannot be validated.
- Small, dependency-light, embeddable (bare-metal friendly via `spark_bits`).
- Open development: issues and PRs welcome; AI-assisted contributions
  disclose the models used.

## Roles

- **Maintainer (Ryan):** decides scope and merges; keeps the spec, changelog,
  and CI honest.
- **Contributors:** propose changes via pull request from `dev`; public API
  changes require a `SPECIFICATION.md` delta and a changelog entry.
- **Users:** downstream projects embedding the crate; bug reports with a
  failing NMEA sentence are the ideal contribution.
