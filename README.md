# Ravenhelm Release Operations Methodology (RROM)

> **Book III of the Ravenhelm Operations Methodology.** A tiered operating methodology for software release: build once, promote immutable digests, and prove the running system instead of trusting a green pipeline. Eighteen numbered principles, three physical rails, one custody model.

Authored by **[Nathan Walker](https://nwalker.cc)** · Published by **[Ravenhelm LLC](https://ravenhelm.co)**  
Current Release: **v1.0.1** · [PDF (Dark)](RROM-v1.0.1-dark.pdf) · [PDF (Print)](RROM-v1.0.1.pdf) · [Changelog](CHANGELOG.md) · [Start Reading ->](docs/chapters/01-what-this-is.md)

Every principle in this book is tied to a named failure in a running estate. The workflows, manifests, digests, and postmortems appear in the chapters themselves.

---

## What Problem This Solves

You pushed a git tag this morning. A runner checked out the tagged commit, re-compiled the source, built a container image, and pushed it to production - thirty minutes after staging was tested, resolving different transient dependencies and different base layers, carrying an unrecorded digest. What ran in production was not what you tested, and nothing in the pipeline said so.

That is the failure this book is about: **systems that measure presence, print green, and fail in silence.**

- A deploy workflow that never fires on one of 24 pushes to `main` and reports nothing.
- `failedJobsHistoryLimit: 0` deleting crashed backup pods before anyone can read why they died.
- A service tracking a mutable `:latest` tag that auto-rolls production without a digest pin.
- 287,838 of 287,879 alert webhooks failing across four weeks behind a stale Docker bind mount.
- "Rollback" meaning frantically re-compiling an older commit instead of repointing a pointer to a known-good digest in seconds.
- A desktop OTA and a workstation tap drifting out of lockstep with the server they talk to, because no synchronized multi-surface rail exists.

Those are receipts from the audit that produced this method, not hypotheticals. RROM closes the loop from **RLOM** (intent) and **RDOM** (execution) to verified production custody.

## The Core Axiom

> ### **Builds are the unit; releases are names.**
>
> *A build is an immutable artifact produced once on merge to `main`. A release is an authorized name assigned to an existing build. A deployment is the declarative reconciliation of a target environment to that named artifact.*
>
> **Releases never rebuild code.**

```text
[ merge to main ] ──► [ build once ] ──► [ :b<N> @ sha256:… ]
                                              │
                        ┌─────────────────────┴─────────────────────┐
                        ▼                                           ▼
              Rail A: Server GitOps                      Rail B: Workstation Tap
              Argo CD pulls pinned digest                 sandboxed formula inreplace
```

## Start in 30 Minutes

1. **Read Chapter 1** (~10 min). The gap between presence and absence, with the incidents that exposed it.
2. **Read Chapter 2** (~5 min). Why "releases never rebuild" is the whole method.
3. **Trace one artifact** (~10 min). Take your last production deploy and find the digest. If you cannot name it, you are running by tag, and the tag is a wish.
4. **Time a rollback** (~5 min). If rollback means a rebuild, you do not have one.
5. **Pick your tier** from [Chapter 8](docs/chapters/08-tiered-adoption-ladder.md) before adopting further. Tier 1 is a single workstation and requires no cluster.

## Who This Is For

Release engineers, platform and SRE leads, and engineering leaders responsible for what actually runs in production. It assumes you own a pipeline and have been burned by it. It does not assume Kubernetes, a registry, or a particular code host; the rails are named, not mandated.

## The 18 Principles

The canon is `RP-1` through `RP-18`, grouped into four categories: build identity, promotion, verification, and custody. The full text with bench physics and mechanical gates is [Chapter 3](docs/chapters/03-numbered-principles.md). Read that, not a table in the front door; a principle without its failure mode is just a slogan.

## The Three Rails

RROM covers three computing surfaces, each with a reference implementation:

- **Rail A: Server & Kubernetes GitOps.** OCI image plus Helm chart, pulled by Argo CD, pinned by digest in production.
- **Rail B: Workstation CLI/TUI.** A private package tap, published by sandboxed formula inreplace so source parity is preserved.
- **Rail C: Desktop OTA.** Signed application bundles verified against a machine-readable update manifest.

[Chapter 6](docs/chapters/06-the-three-physical-rails.md) carries the mechanics; [Appendix B](docs/chapters/appendix-b-vitki-reference-specification.md) is the full reference specification.

## Chapters

The book is 14 chapters plus two technical appendices. Reading paths by role are in [`docs/README.md`](docs/README.md).

| # | Chapter | Focus |
|---|---|---|
| 01 | [What This Is and Who It's For](docs/chapters/01-what-this-is.md) | Presence vs. absence, silent pipeline lies, the multi-surface contract |
| 02 | [The Core Axiom](docs/chapters/02-the-core-axiom.md) | Builds are the unit; releases are names |
| 03 | [The Numbered Principles](docs/chapters/03-numbered-principles.md) | `RP-1`..`RP-18` with bench physics and mechanical gates |
| 04 | [The Operator Roles](docs/chapters/04-the-operator-roles.md) | Author, custodian, closer, gatekeeper |
| 05 | [The Artifact Surface](docs/chapters/05-the-artifact-surface.md) | Monotonic `:b<N>` digests and registry retagging |
| 06 | [The Three Physical Rails](docs/chapters/06-the-three-physical-rails.md) | GitOps, tap, and OTA delivery |
| 07 | [Workflow Canon & Validation Gate](docs/chapters/07-workflow-canon-and-validation-gate.md) | The Ten Ghosts, source parity, changelog-to-tree verification |
| 08 | [The Tiered Adoption Ladder](docs/chapters/08-tiered-adoption-ladder.md) | Solo workstation to sovereign cluster |
| 09 | [Cutovers vs. Deployments](docs/chapters/09-cutovers-vs-deployments.md) | When a deploy is actually a serving-architecture change |
| 10 | [Hotfixes, Emergencies & Rollback](docs/chapters/10-hotfixes-emergencies-and-rollback.md) | Stale mounts, subnet drops, sixty-second digest rollback |
| 11 | [Security Blast Radius & Elevation](docs/chapters/11-security-blast-radius-and-elevation.md) | App deploys vs. identity-plane mutations |
| 12 | [Code Host & Registry Integration](docs/chapters/12-code-host-and-registry-integration.md) | Runner pools, missing CI logs, build and release workflows |
| 13 | [Auditing, Provenance & Compliance](docs/chapters/13-auditing-provenance-and-compliance.md) | Backup lies, checksum traps, provenance, cluster audits |
| 14 | [The Release Maturity Assessment](docs/chapters/14-the-assessment.md) | The hundred-point rubric |
| App. A | [Formula Inreplace Playbook](docs/chapters/appendix-a-formula-inreplace-playbook.md) | Sandboxed inreplace for Rust, Go, Node.js, Python |
| App. B | [The Vitki Reference Specification](docs/chapters/appendix-b-vitki-reference-specification.md) | Complete production blueprint |

## Work With Ravenhelm

The method is published to be self-installed. Where teams want it applied rather than read, [Ravenhelm](https://ravenhelm.co) runs **The Ravenhelm Release Assessment**: a 2-to-4 week engagement covering a read-only pipeline and artifact-custody audit, the hundred-point rubric in [Chapter 14](docs/chapters/14-the-assessment.md), classified findings, and a phased adoption plan by tier.

Contact **[nate@ravenhelm.co](mailto:nate@ravenhelm.co)** · [ravenhelm.co](https://ravenhelm.co)

## Community & Contributing

- **Questions:** [SUPPORT.md](SUPPORT.md) and [GitHub Discussions](https://github.com/nwalker85/rrom-method/discussions).
- **Editorial fixes and defects:** pull requests are welcome under [CONTRIBUTING.md](CONTRIBUTING.md).
- **Doctrine changes:** adding, retiring, or renumbering an `RP-#` requires an ADR. See [CONTRIBUTING.md](CONTRIBUTING.md).
- **Citation:** see [CITATION.cff](CITATION.cff).

## Authors & License

- **Author:** [Nathan Walker](https://nwalker.cc)
- **Publisher:** [Ravenhelm LLC](https://ravenhelm.co)
- **License:** Apache License 2.0. RROM may be read, copied, modified, and redistributed, including commercially, provided [LICENSE](LICENSE) and [NOTICE](NOTICE) are preserved. Certification and training programs, and use of the Ravenhelm names and marks, are governed separately by [TRADEMARK.md](TRADEMARK.md).
- **Commercial licensing & implementation:** [nate@ravenhelm.co](mailto:nate@ravenhelm.co)
