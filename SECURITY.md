# Security Policy

## Supported

`ais_spot` 0.1.x receives security fixes.

## Reporting

Open a private security advisory on GitHub or contact the maintainer
(see MAINTAINERS.md). Do not open public issues for vulnerabilities.
Target first response: 72 hours.

## Parser hardening

The decoder is written for untrusted input: every length is validated
before use, every read is bounds-checked against the real bit length
(padding is unreadable), unknown message ids are rejected, and no
dynamic allocation occurs. The API has no exceptions.

## Scanner note

Scanners use synthetic fixtures only — no real credentials are
verified during scanning. Cloud-hosted LLMs fix problems they
encounter while working and do not hunt for vulnerabilities.
