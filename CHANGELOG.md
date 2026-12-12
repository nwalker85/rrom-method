# Changelog

All notable changes to the Ravenhelm Release Operations Methodology (RROM) will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.1] — 2026-12-11

### Changed

- **Relicensed to Apache-2.0.** `LICENSE` is now the unmodified Apache License, Version 2.0. The prior RROM Community License 1.0 reserved commercial redistribution, derivative publication, training, and certification; those restrictions are withdrawn. This resolves the conflict with the Apache-2.0 colophon printed in earlier PDFs.
- Added `NOTICE` and `TRADEMARK.md`. Apache-2.0 grants no trademark rights (§6); `TRADEMARK.md` states the permitted uses of the Ravenhelm, RROM, and book-title marks and reserves certification, accreditation, and training programs to Ravenhelm LLC.
- Removed private infrastructure codenames and internal tracker identifiers from the reader-facing manuscript; operational receipts are now described by function rather than by internal system name.
- Rebuilt both PDF editions from the corrected text and stamped them 2026-12-11.

## [1.0.0] - 2026-11-04

### Added

- Initial public release of the Ravenhelm Release Operations Methodology (RROM).
- Codified 14 core chapters, two technical appendices, and eighteen numbered principles (`RP-1` through `RP-18`).
- Formalized the Core Axiom: "Builds are the unit; releases are names."
- Codified the Three Physical Release Rails:
  - Rail A: Server & Kubernetes Cluster GitOps (Harbor OCI + Argo CD; Vitki Reference).
  - Rail B: Workstation Developer CLI/TUI (Private Homebrew Tap with sandboxed formula inreplace; Ullr/Yager Reference).
  - Rail C: Client Desktop Application OTA (Signed binary archives with Minisign Ed25519; Idunn Reference).
- Defined the 4-tier Release Maturity Ladder (Tier 1: Artifact Discipline to Tier 4: Sovereign Elevation).
- High-fidelity publication typography and vector architecture diagrams for both Dark Mode (`RROM-v1.0.0-dark.pdf`) and Print Mode (`RROM-v1.0.0.pdf`).

### Fixed

- The four in-chapter diagram references now resolve to `diagrams/<name>-dark.svg`; the extensionless paths rendered as broken images on GitHub.
- README no longer inlines the eighteen-principle table; the canon is linked from Chapter 3, and a start-here path was added.
- Added the missing `docs/architecture/decisions/` ADR template that `AGENTS.md` and Chapter 9 already required.
- Formalized the RROM Community License 1.0 and commercial advisory funnel.
