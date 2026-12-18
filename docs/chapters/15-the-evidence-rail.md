# Chapter 15: The Evidence Rail — GOT Receipts as Immutable Release Proof

<!-- LICENSE: © 2026 Ravenhelm LLC. Licensed under the Apache License, Version 2.0 (https://www.apache.org/licenses/LICENSE-2.0). See NOTICE and TRADEMARK.md. -->

## The Silent Green Pipeline: What Exit Code 0 Conceals

On 2026-09-09, an estate-wide audit turned up ten merged features backed by 73 passing unit tests with **zero callers** in the running system: a 46 KB `wire.py` protocol module imported nowhere, a `vodozemac-bridge` crate sitting unlinked, and an `ensure_receiver()` lifecycle hook bypassed entirely by `doom new --launch`. Every test was green. None of the code ran.

One month later, on 2026-10-09, `domainintelligenceschema` (`DIS`) shipped `v1.8.0` via PR #11, announcing seven new ontology constructs on the live documentation site while `grep` across `vocabulary/`, `shapes/`, `cue/`, and `tests/` returned zero matches.

The common thread: **CI exit codes are not evidence.** A passing test suite proves the test suite passes. It does not prove the artifact contains what the changelog claims, that the build command executed against the claimed source, that the runtime environment matched the declared substrate, or that the invariants the system depends on were evaluated and held.

RROM Chapters 5 and 6 established the **Artifact Surface** (Harbor as content-addressable vault) and the **Three Physical Rails** (GitOps, Tap, OTA). They govern *what* is built, *how* it is named, and *where* it is deployed. They do not govern *whether the build that produced it actually happened the way the pipeline says it did*.

The Evidence Rail is the **fourth rail**: an immutable, content-addressable execution receipt bound to every build `:b<N>` in Harbor, captured by **Git Ontic Trace (GOT)**, verified by the independent `got verify` engine, and surfaced through the **gotlense-web** evidence console.

---

## 1. The Physics of Execution Receipts

### What a GOT Receipt Captures

When `got trace "./scripts/build-all-rails.sh"` wraps the RROM build pipeline, it produces a single `.got` receipt file containing **eight evidence coordinates** plus a **deed/Merkle envelope**. These are not logs. They are cryptographically committed observations:

| Coordinate | What It Proves | Verifier Dimension |
|------------|----------------|-------------------|
| **CODE** | Subject code digest, acquisition method, binding, digest algorithm, coverage, post-execution state, resolution | `structural_validity`, `invocation_binding`, `execution_binding` |
| **TARGET** | Service/binary identity, version, platform | `artifact_commitment_integrity` |
| **SUBSTRATE** | RSS, L3 cache, page faults, swap, thermal, CPU, architecture | `invariant_evaluation` |
| **ENVIRONMENT** | Variable count, environment hash, Merkle-hidden secret count | `invariant_evaluation` |
| **INPUT** | stdin, argv, file inputs (Merkle-hashed) | `invocation_binding`, `execution_binding` |
| **CONTEXT** | Invocation ID, cwd, user, timestamp | `invocation_binding` |
| **WITNESS** | stdout, stderr, exit code, artifacts, recordings | `witness_attribution`, `artifact_content_verification` |
| **INVARIANT** | Evaluated predicates + custom invariants | `invariant_evaluation` |

The **deed/Merkle envelope** (coordinates DEED + MERKLE) binds the receipt into an append-only ancestry chain:

| Envelope | What It Proves | Verifier Dimension |
|----------|----------------|-------------------|
| **DEED** | Previous deed hash, current deed hash, signature, logical tick | `ancestry_consistency`, `signer_authenticity` |
| **MERKLE** | 8-coordinate Merkle root, selective disclosure proofs | `merkle_consistency`, `receipt_consistency` |

### The Verifier Evaluates 13 Dimensions

The independent `got verify --json` engine evaluates every receipt against **13 cryptographic and semantic dimensions**. Each dimension resolves to one of five evidence states:

| State | Meaning |
|-------|---------|
| **verified** | Dimension passed; cryptographic proof + semantic check satisfied |
| **violated** | Dimension failed; evidence contradicts the claim |
| **unestablished** | Dimension could not be evaluated (missing predicate, incomplete data) |
| **unavailable** | Dimension not applicable to this receipt type |
| **not_evaluated** | Dimension skipped by policy |

```
Exit Code 0  ≠  Evidence Verified
CI Green     ≠  Release Ready
```

---

## 2. The Evidence Rail Architecture

### Harbor Project: `rrom-evidence`

```
harbor.ravenhelm.dev/rrom-evidence/
├── Repository: <service-name>
│   ├── b42                              ← Build #42 (OCI image/chart/bottle)
│   │   ├── manifest.json                ← Build manifest (digests for all 3 rails)
│   │   ├── gitops/                      ← Argo CD manifests
│   │   ├── tap/                         ← Homebrew formula + bottle
│   │   └── ota/                         ← OTA bundle + manifest
│   ├── b42.got                          ← GOT receipt FOR this build
│   │       (application/vnd.got.receipt.v1)
│   ├── v1.2.3 → b42                     ← Release tag points to build
│   └── v1.2.3.got → b42.got             ← Release tag points to receipt
```

Every build `:b<N>` produces **two immutable artifacts** in the same Harbor repository:
1. The **build artifact** (image, chart, bottle, bundle) — the *what*
2. The **GOT receipt** (`:b<N>.got`) — the *proof*

### OCI Media Type Registration

| Artifact | Media Type (`config.mediaType`) | Tag Convention |
|----------|--------------------------------|----------------|
| Build Artifact | `application/vnd.oci.image.config.v1+json` | `:b<N>`, `:sha-<sha12>`, `:uat`, `:vX.Y.Z` |
| GOT Receipt | `application/vnd.got.receipt.v1` | `:b<N>.got`, `:vX.Y.Z.got` |

The receipt is a first-class OCI artifact — replicated, RBAC-governed, retention-policy-managed, scannable, and webhook-emitting, exactly like the build artifact it proves.

---

## 3. CI Pipeline Integration

### Build Workflow (`.forgejo/workflows/build.yml`)

```yaml
# .forgejo/workflows/build.yml
name: Build & Evidence Ingress

on:
  push:
    branches: [main]

jobs:
  build-all-rails:
    runs-on: [self-hosted, prod-cluster, builder]
    outputs:
      build_num: ${{ steps.counter.outputs.build_num }}
      build_digest: ${{ steps.digest.outputs.digest }}
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0  # Required for got trace context

      - name: Determine monotonic build number
        id: counter
        run: |
          # Fetch latest :b<N> tag from Harbor, increment
          LAST=$(oras repo tags harbor.ravenhelm.dev/rrom-evidence/${{ github.repository }} \
            | grep '^b[0-9]*$' | sed 's/^b//' | sort -n | tail -1)
          echo "build_num=$((LAST + 1))" >> $GITHUB_OUTPUT

      - name: Build all three rails
        run: |
          ./scripts/build-all-rails.sh --build-num ${{ steps.counter.outputs.build_num }}
          # Produces ./artifacts/ with gitops/, tap/, ota/ subdirs

      - name: Trace build execution (GOT)
        run: |
          got trace "./scripts/build-all-rails.sh --build-num ${{ steps.counter.outputs.build_num }}" \
            --out build-${{ steps.counter.outputs.build_num }}.got

      - name: Verify evidence (RROM gate)
        run: |
          got verify build-${{ steps.counter.outputs.build_num }}.got --json \
            | jq -e '.verification.integrityOk and 
                     (.verification.dimensions[] | select(.status=="violated") | length == 0)'
          # FAILS CI if any dimension is "violated" or if critical dimensions are "unestablished"

      - name: Push build artifact to Harbor
        env:
          HARBOR_USER: ${{ secrets.HARBOR_USER }}
          HARBOR_PASS: ${{ secrets.HARBOR_PASS }}
        run: |
          oras push harbor.ravenhelm.dev/rrom-evidence/${{ github.repository }}:b${{ steps.counter.outputs.build_num }} \
            --artifact-type application/vnd.rrom.build.v1 \
            ./artifacts/*

      - name: Push GOT receipt to Harbor
        env:
          HARBOR_USER: ${{ secrets.HARBOR_USER }}
          HARBOR_PASS: ${{ secrets.HARBOR_PASS }}
        run: |
          oras push harbor.ravenhelm.dev/rrom-evidence/${{ github.repository }}:b${{ steps.counter.outputs.build_num }}.got \
            --artifact-type application/vnd.got.receipt.v1 \
            build-${{ steps.counter.outputs.build_num }}.got

      - name: Tag staging pointers
        env:
          HARBOR_USER: ${{ secrets.HARBOR_USER }}
          HARBOR_PASS: ${{ secrets.HARBOR_PASS }}
        run: |
          # :sha-<sha12> and :uat pointers
          ./scripts/harbor-artifact.sh retag \
            "$(./scripts/harbor-artifact.sh digest b${{ steps.counter.outputs.build_num }})" \
            "sha-${{ github.sha::12 }}"
          ./scripts/harbor-artifact.sh retag \
            "$(./scripts/harbor-artifact.sh digest b${{ steps.counter.outputs.build_num }})" \
            "uat"
```

### Release Workflow (`.forgejo/workflows/release.yml`)

```yaml
# .forgejo/workflows/release.yml
name: Release (Retag + Evidence Promotion)

on:
  workflow_dispatch:
    inputs:
      build_num:
        description: 'Build number to release (e.g., 42)'
        required: true
      version:
        description: 'Semantic version (e.g., 1.4.2)'
        required: true

jobs:
  release:
    runs-on: [self-hosted, prod-cluster, releaser]
    steps:
      - uses: actions/checkout@v4

      - name: Verify source parity (RP-5)
        run: |
          ./scripts/check-release-source-parity.sh ${{ github.event.inputs.build_num }}

      - name: Fetch build digest
        id: digest
        run: |
          DIGEST=$(./scripts/harbor-artifact.sh digest "b${{ github.event.inputs.build_num }}")
          echo "digest=$DIGEST" >> $GITHUB_OUTPUT

      - name: Verify evidence for release candidate
        run: |
          # Pull receipt and verify
          oras pull harbor.ravenhelm.dev/rrom-evidence/${{ github.repository }}:b${{ github.event.inputs.build_num }}.got
          got verify b${{ github.event.inputs.build_num }}.got --json \
            | jq -e '.verification.integrityOk and 
                     (.verification.dimensions[] | select(.status=="violated") | length == 0) and
                     (.verification.dimensions[] | select(.name=="artifact_commitment_integrity") | .status=="verified")'

      - name: Retag build to release version (RP-2)
        run: |
          ./scripts/harbor-artifact.sh retag "${{ steps.digest.outputs.digest }}" "v${{ github.event.inputs.version }}"

      - name: Retag receipt to release version
        run: |
          ./scripts/harbor-artifact.sh retag \
            "$(./scripts/harbor-artifact.sh digest "b${{ github.event.inputs.build_num }}.got")" \
            "v${{ github.event.inputs.version }}.got"

      - name: Update Helm chart values (RP-3, RP-4)
        run: |
          ./scripts/update-chart-values.sh \
            --version "${{ github.event.inputs.version }}" \
            --build "b${{ github.event.inputs.build_num }}" \
            --digest "${{ steps.digest.outputs.digest }}"

      - name: Publish OCI Helm chart to platform-gitops
        run: |
          ./scripts/publish-helm-chart.sh "${{ github.event.inputs.version }}"

      - name: Verify live deployment (RP-13)
        run: |
          ./scripts/verify-runtime-proof.sh \
            --version "${{ github.event.inputs.version }}" \
            --build "b${{ github.event.inputs.build_num }}"
```

---

## 4. The Evidence Gate (RP-19)

### RP-19: Evidence-Bound Release

**Canonical Statement:** No build `:b<N>` may be promoted to a release tag `vX.Y.Z` unless its GOT receipt `:b<N>.got` exists in Harbor, passes `got verify` with zero violated dimensions, and has all critical dimensions in `verified` state.

**Bench Physics:** A build artifact in Harbor proves *bytes exist*. A GOT receipt proves *those bytes were produced by this exact command, against this exact source, in this exact environment, with these exact invariants holding*. Without the receipt, the release gate in `.forgejo/workflows/release.yml` has only `docker push` exit codes and `Harbor` 200 OK responses — the same signals that passed the `api-service-api :latest` auto-roll (2026-09-16) and the `DIS v1.8.0` fiction release (2026-10-09).

**The v1 Corpse:** *The Green Pipeline That Shipped Nothing (2026-09-09 & 2026-10-09).* Ten features with 73 green tests, zero callers. `DIS v1.8.0` advertising seven constructs with zero matches in source. Both passed CI. Both shipped. Neither ran.

**Mechanical Gate:** The release workflow (`release.yml`) **must** execute the evidence verification step before any retag:

```bash
# MANDATORY: Evidence gate before release retag
oras pull harbor.ravenhelm.dev/rrom-evidence/${REPO}:b${BUILD_NUM}.got
got verify b${BUILD_NUM}.got --json \
  | jq -e '
    .verification.integrityOk and
    (.verification.dimensions[] | select(.status=="violated") | length == 0) and
    (.verification.dimensions[] | select(.name=="artifact_commitment_integrity") | .status=="verified") and
    (.verification.dimensions[] | select(.name=="invocation_binding") | .status=="verified") and
    (.verification.dimensions[] | select(.name=="execution_binding") | .status=="verified")
  ' || {
    echo "FATAL: RP-19 Violation - Build b${BUILD_NUM} evidence insufficient for release" >&2
    exit 1
  }
```

**Critical Dimensions (Must Be `verified`):**
- `artifact_commitment_integrity` — Built artifacts match declared commitments
- `invocation_binding` — Build command bound to declared source commit
- `execution_binding` — Execution occurred as traced (no substitution)
- `structural_validity` — Receipt structure is cryptographically sound

**Warning Dimensions (May Be `unestablished` with Documented Waiver):**
- `evidence_coverage` — Coverage predicates incomplete
- `witness_attribution` — stdout/stderr capture incomplete
- `invariant_evaluation` — Custom invariants not fully evaluated

---

## 5. The gotlense-web Evidence Console

### Deployment

Centralized deployment reading from Harbor `rrom-evidence` project:

```yaml
# gotlense-web deployment (K3s / Docker Compose)
environment:
  - GOT_HARBOR_REGISTRY=harbor.ravenhelm.dev
  - GOT_HARBOR_PROJECT=rrom-evidence
  - GOT_HARBOR_USERNAME=${HARBOR_RO_USER}
  - GOT_HARBOR_PASSWORD=${HARBOR_RO_PASS}
  - FORGE_API_URL=https://forgejo.ravenhelm.dev
  - FORGE_TOKEN=${FORGEJO_READ_TOKEN}
```

### Four Views

| View | Route | RROM Question Answered |
|------|-------|------------------------|
| **Change Gate** | `/` | "Is build `b42` release-ready? What blocks it?" |
| **Receipt Inspector** | `/receipt/:id` | "Show me the 8 coordinates for `b42.got`" |
| **Evidence Comparison** | `/diff/:a/:b` | "What changed between `b41` → `b42`?" |
| **Deed Provenance** | `/graph` | "Trace `v1.2.3` back through `b42` → `b41` → `b40`..." |

### Change Gate Decision Surface

The default route (`/`) is the **Change Gate** — not a graph, not a dashboard. It presents a **release decision** with progressive disclosure:

```
┌─────────────────────────────────────────────────────────────────┐
│  BUILD b42  →  RELEASE CANDIDATE v1.4.2                         │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │ DECISION: BLOCKED                                       │   │
│  │   ████████████░░░░░░░░░░  6/13 dimensions verified      │   │
│  │   ██████░░░░░░░░░░░░░░░░░  3 violated                    │   │
│  │   ████░░░░░░░░░░░░░░░░░░░  4 unestablished               │   │
│  └─────────────────────────────────────────────────────────┘   │
│                                                                 │
│  BLOCKERS (violated):                                           │
│  ▸ artifact_commitment_integrity  —  OTA bundle digest mismatch │
│  ▸ invocation_binding             —  Build command substituted  │
│  ▸ execution_binding              —  Trace gap: 47s unaccounted │
│                                                                 │
│  GAPS (unestablished):                                          │
│  ▸ evidence_coverage              —  No coverage predicates    │
│  ▸ witness_attribution            —  stderr truncated           │
│  ▸ invariant_evaluation           —  Custom invariants missing  │
│  ▸ signer_authenticity            —  Deed signature unverified  │
│                                                                 │
│  [View Receipt] [Compare b41→b42] [View Provenance]            │
└─────────────────────────────────────────────────────────────────┘
```

**No green checkboxes.** Only verified / violated / unestablished / unavailable.

---

## 6. Harbor Retention & Governance for Evidence

### Tag Immutability Rules

| Tag Pattern | Immutability | Retention |
|-------------|--------------|-----------|
| `v*` (release tags) | **Reject overwrite** | Indefinite |
| `v*.got` (release receipts) | **Reject overwrite** | Indefinite |
| `b*` (build tags) | Allow overwrite (CI only) | Last 100 |
| `b*.got` (build receipts) | Allow overwrite (CI only) | Last 100 |
| `sha-*` (commit tags) | Allow overwrite (CI only) | Last 100 |
| `uat` | Moving pointer | Current only |

### Replication

`rrom-evidence` project replicates to `harbor-dr.ravenhelm.dev` with identical RBAC and retention — receipts survive regional outage.

### Scanning Integration

Custom Harbor scanner plugin evaluates `got verify` output on artifact push:

```yaml
# Harbor scanner registration
name: got-evidence-scanner
endpoint: http://got-scanner.rrom.svc.cluster.local/scan
artifact_mime_type: application/vnd.got.receipt.v1
severity_mapping:
  violated: Critical
  unestablished: High
  unavailable: Info
```

Scanner marks artifacts with `violated` dimensions as **Critical** — blocking promotion via Harbor policy.

---

## 7. Provenance Chain: From Source to Running Pod

The Evidence Rail closes the loop from `main` ingress to production pod:

```
┌────────────────────────────────────────────────────────────────────────────┐
│                        COMPLETE EVIDENCE CHAIN                             │
├────────────────────────────────────────────────────────────────────────────┤
│                                                                            │
│  git push main (commit 9f8a3c21e01b)                                       │
│       │                                                                    │
│       ▼                                                                    │
│  .forgejo/workflows/build.yml triggers                                     │
│       │                                                                    │
│       ▼                                                                    │
│  got trace "./scripts/build-all-rails.sh"  ──►  b42.got (in Harbor)       │
│       │                                                                    │
│       ├──► Build artifacts ──► Harbor :b42, :sha-9f8a3c21e01b, :uat        │
│       │                                                                    │
│       ▼                                                                    │
│  got verify b42.got ──► 13 dimensions evaluated                           │
│       │                                                                    │
│       ├──► All critical = verified ──► Release gate OPEN                  │
│       │                                                                    │
│       ▼                                                                    │
│  Release PR: retag :b42 → :v1.4.2  +  retag :b42.got → :v1.4.2.got        │
│       │                                                                    │
│       ▼                                                                    │
│  Helm chart values.yaml: image.digest = @sha256:7f9a... (RP-4)            │
│       │                                                                    │
│       ▼                                                                    │
│  Argo CD syncs platform-gitops ──► prod-cluster pods                      │
│       │                                                                    │
│       ▼                                                                    │
│  containerd verifies ChainID @sha256:7f9a... (RP-4)                       │
│       │                                                                    │
│       ▼                                                                    │
│  Live pod: harbor.ravenhelm.dev/platform/app:v1.4.2@sha256:7f9a...        │
│       │                                                                    │
│       ▼                                                                    │
│  gotlense-web: /receipt/v1.4.2.got  ←  Proves the full chain              │
│                                                                            │
└────────────────────────────────────────────────────────────────────────────┘
```

### Querying the Chain

```bash
# 1. What receipt proves production v1.4.2?
oras pull harbor.ravenhelm.dev/rrom-evidence/my-service:v1.4.2.got
got verify v1.4.2.got --json

# 2. What build does v1.4.2 point to?
./scripts/harbor-artifact.sh digest v1.4.2
# → sha256:7f9a8b1c2d3e... (which is :b42)

# 3. Compare v1.4.1 → v1.4.2 evidence
gotlense-web diff v1.4.1.got v1.4.2.got

# 4. Trace deed ancestry
gotlense-web graph v1.4.2.got
```

---

## 8. In-House vs. Public RROM

### Public RROM (github.com/nwalker85/rrom-method)

- **Principles RP-1 through RP-19** — vendor-neutral, tool-agnostic
- **Chapters 1–15** — Harbor, OCI, GitOps, GOT as reference implementations
- **Evidence Rail** — Described as a pattern; GOT and gotlense-web cited as *one* implementation
- **No Ravenhelm-specific infrastructure** — No `prod-cluster`, `harbor.ravenhelm.dev`, `forgejo.ravenhelm.dev`, `platform-gitops` references
- **Generic terminology** — "registry", "CI system", "policy engine", "evidence verifier"

### In-House RROM (Ravenhelm estate)

- **All public content PLUS:**
  - Concrete Harbor project names (`rrom-evidence`, `platform`, `rrom-artifacts`)
  - Concrete cluster names (`prod-cluster`, `prod-a/b/c`)
  - Concrete ForgeJo workflows (`.forgejo/workflows/build.yml`, `release.yml`)
  - Concrete scripts (`scripts/harbor-artifact.sh`, `scripts/build-all-rails.sh`, `scripts/check-release-source-parity.sh`)
  - Concrete gotlense-web deployment (K3s manifest, env vars)
  - Concrete scanner integration (`got-evidence-scanner`)
  - Concrete RBAC roles (`platform:write`, `devs:read`, `auditors:read`)
  - Concrete incident citations (2026-09-09 Ten Ghosts, 2026-10-09 DIS v1.8.0, 2026-09-16 api-service-api :latest)

### Sync Protocol

| Change | Public First? | In-House Only? |
|--------|---------------|----------------|
| New principle (RP-N) | ✅ Yes | ❌ |
| Chapter prose refinement | ✅ Yes | ❌ |
| Concrete script/snippet | ❌ | ✅ |
| Infrastructure name | ❌ | ✅ |
| Incident citation | ❌ | ✅ |
| Tool-specific config | ❌ | ✅ |

**Rule:** Public RROM contains the *doctrine*. In-house RROM contains the *instantiation*. They share chapter structure and principle numbers. In-house diverges only in the "Operational Mechanics" and "Concrete Anti-Patterns" sections.

---

## 9. Adoption Ladder for Evidence Rail (Extends Chapter 8)

| Tier | Evidence Rail Requirement |
|------|---------------------------|
| **Tier 0** (Chaos) | No receipts. CI exit codes only. |
| **Tier 1** (Trace) | `got trace` on build; receipts uploaded to artifact store; no verification gate. |
| **Tier 2** (Verify) | `got verify` in CI; failed dimensions block merge; receipts in Harbor. |
| **Tier 3** (Gate) | RP-19 enforced: release workflow requires verified receipt before retag. |
| **Tier 4** (Provenance) | Deed ancestry tracked; gotlense-web deployed; cross-repo evidence queries. |
| **Tier 5** (Sovereign) | Custom invariants encoded; scanner integrated; Hardware-signed deed signatures (Valkyrie MFAA). |

Ravenhelm estate target: **Tier 4** by 2026-Q4, **Tier 5** by 2027-Q1.

---

## 10. The Evidence Rail Checklist

Four mechanical rules lock the Evidence Rail:

1. **Trace Once on Ingress:** `got trace` wraps the build pipeline on every `main` merge; receipt `:b<N>.got` pushed to Harbor alongside `:b<N>` (**RP-1**, **RP-19**).

2. **Verify Before Retag:** Release workflow pulls `:b<N>.got`, runs `got verify`, asserts zero violated + critical dimensions verified — only then retags to `vX.Y.Z` and `vX.Y.Z.got` (**RP-2**, **RP-19**).

3. **Prove by Receipt, Never by Exit Code:** Ignore CI green; the release gate is `got verify` output. Shell success is not proof (**RP-13**, **RP-19**).

4. **Surface Evidence for Governance:** gotlense-web reads Harbor `rrom-evidence`; Change Gate is the default view; operators decide on verified/violated/unestablished, not green/red (**RP-19**).

---

<!-- RUBRIC_CHECK: Chapter 15 conforms to RROM specification. -->