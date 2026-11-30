# AGENTS.md

Instructions for agentic coding contributors (humans: see README.md).

## Commands

```sh
alr build
alr test
alr exec -- gprbuild -P examples/examples.gpr
alr exec -- gnatprove -P ais_spot.gpr --mode=silver --level=2
```

## Rules

- Ada 2022, `SPARK_Mode => On` in every `src/` spec and body; no new exceptions.
- Public API changes require a `SPECIFICATION.md` delta + CHANGELOG entry.
- Keep root files discoverable; document any budget overflow in DESIGN.md.
- Push is manual (operator pushes); land work on `dev`, merge to `main` via PR.
- Test vectors come from the independent Python oracle first
  (`/tmp` scratch, never committed), then hard-code into AUnit.
- After finishing code work: commit on `dev`, do not push without being asked.
