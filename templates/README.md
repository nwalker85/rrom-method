# RROM Templates

This directory contains reusable templates for implementing the Ravenhelm Release Operations Methodology (RROM) in your repositories.

## Pipeline Templates (`pipelines/`)

### `build.yml` — Build & Evidence Ingress

Complete Forgejo Actions workflow implementing:
- **Rail A (GitOps)**: Container images + Helm charts
- **Rail B (Tap)**: Homebrew formula + bottles  
- **Rail C (OTA)**: Firmware bundles + manifests
- **Evidence Rail**: GOT execution receipts via `got trace`
- **RP-19 Gate**: `got verify` with zero violated + critical verified
- Harbor push for both build artifacts and GOT receipts
- Staging pointers (`:sha-<sha12>`, `:uat`)

**Required secrets**: `HARBOR_USER`, `HARBOR_PASS`

### `release.yml` — Release with Evidence Gate

Complete ForgeJo Actions workflow implementing:
- **RP-5**: Source parity verification
- **RP-19**: Evidence gate (MANDATORY before retag)
- **RP-2**: Retag build to release version
- **RP-3, RP-4**: Helm chart values with immutable digest
- **RP-9**: OCI Helm chart publication to platform-gitops
- **RP-13**: Runtime proof verification

**Required secrets**: `HARBOR_USER`, `HARBOR_PASS`

## Script Templates (`scripts/`)

| Script | Purpose | RROM Principles |
|--------|---------|----------------|
| `build-all-rails.sh` | Build all 3 rails + manifest | RP-1 |
| `check-release-source-parity.sh` | Verify release PR touches zero source | RP-5 |
| `update-chart-values.sh` | Update Helm values with release digest | RP-3, RP-4 |
| `publish-helm-chart.sh` | Publish OCI Helm chart to platform-gitops | RP-9 |
| `verify-runtime-proof.sh` | Prove live deployment matches release | RP-13 |
| `harbor-artifact.sh` | Harbor artifact management (digest, retag, list, delete) | RP-2, RP-4 |

## Quick Start

1. Copy pipeline templates to your repo:
   ```bash
   cp templates/pipelines/build.yml .forgejo/workflows/build.yml
   cp templates/pipelines/release.yml .forgejo/workflows/release.yml
   ```

2. Copy scripts to your repo:
   ```bash
   cp templates/scripts/*.sh scripts/
   chmod +x scripts/*.sh
   ```

3. Customize `build-all-rails.sh` for your build process

4. Add required secrets to Forgejo repository settings:
   - `HARBOR_USER` — Harbor username with write access to `rrom-evidence`
   - `HARBOR_PASS` — Harbor password/token

5. Push to `main` to trigger first build

## Evidence Rail Integration

The pipelines implement the **Evidence Rail** (Chapter 15, RP-19):

1. **Build**: `got trace` wraps `build-all-rails.sh` → produces `b<N>.got`
2. **Verify**: `got verify` evaluates 13 dimensions → fails CI if violated
3. **Push**: Both `b<N>` (build) and `b<N>.got` (receipt) pushed to Harbor
4. **Release**: Release workflow pulls `b<N>.got`, verifies again, then retags

## Harbor Project Structure

```
harbor.ravenhelm.dev/rrom-evidence/
├── <repository>/
│   ├── b42                    ← Build artifact (OCI)
│   ├── b42.got                ← GOT receipt (application/vnd.got.receipt.v1)
│   ├── sha-a1b2c3d4e5f6       ← Commit pointer
│   ├── uat                    ← UAT pointer
│   ├── v1.2.3 → b42           ← Release tag
│   └── v1.2.3.got → b42.got   ← Release receipt tag
```

## Media Types

| Artifact | Media Type |
|----------|------------|
| Build Artifact | `application/vnd.rrom.build.v1` |
| GOT Receipt | `application/vnd.got.receipt.v1` |
| Helm Chart | `application/vnd.cncf.helm.chart.content.v1+tar+gzip` |

## References

- [Chapter 15: The Evidence Rail](../docs/chapters/15-the-evidence-rail.md)
- [RP-19: Evidence-Bound Release](../docs/chapters/03-numbered-principles.md#rp-19-evidence-bound-release)
- [Chapter 5: The Artifact Surface](../docs/chapters/05-the-artifact-surface.md)
- [Chapter 6: The Three Physical Rails](../docs/chapters/06-the-three-physical-rails.md)