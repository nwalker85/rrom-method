#!/usr/bin/env bash
#
# build-all-rails.sh — Build all three RROM physical rails + Evidence Rail
#
# This script builds the three physical rails (GitOps, Tap, OTA) and produces
# artifacts in ./artifacts/ with the following structure:
#
# ./artifacts/
#   ├── gitops/          # Argo CD manifests, Helm charts
#   ├── tap/             # Homebrew formula + bottle
#   └── ota/             # OTA bundle + manifest
#
# The script is wrapped by `got trace` in the CI pipeline to produce
# the GOT execution receipt (Evidence Rail).
#
# Usage: ./scripts/build-all-rails.sh --build-num <N>
#
# Exit codes:
#   0 - Success
#   1 - Build failed
#   2 - Invalid arguments
#   3 - Missing dependencies

set -euo pipefail

# Default values
BUILD_NUM=""
VERSION=""
OUTPUT_DIR="./artifacts"

# Parse arguments
while [[ $# -gt 0 ]]; do
  case $1 in
    --build-num)
      BUILD_NUM="$2"
      shift 2
      ;;
    --version)
      VERSION="$2"
      shift 2
      ;;
    --output-dir)
      OUTPUT_DIR="$2"
      shift 2
      ;;
    -h|--help)
      echo "Usage: $0 --build-num <N> [--version <VERSION>] [--output-dir <DIR>]"
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 2
      ;;
  esac
done

if [[ -z "${BUILD_NUM}" ]]; then
  echo "ERROR: --build-num is required" >&2
  exit 2
fi

echo "Building all rails for build b${BUILD_NUM}..."
echo "Output directory: ${OUTPUT_DIR}"

# Clean and create output directory
rm -rf "${OUTPUT_DIR}"
mkdir -p "${OUTPUT_DIR}/gitops" "${OUTPUT_DIR}/tap" "${OUTPUT_DIR}/ota"

# ============================================================
# RAIL A: GitOps (K3s/Argo CD)
# ============================================================
echo "=== Building Rail A: GitOps ==="

# Example: Build Docker image and generate Helm chart
# Replace with your actual build commands

# Build container image
# docker build -t "${HARBOR_REGISTRY}/${HARBOR_PROJECT}/${REPO}:b${BUILD_NUM}" .

# Generate Helm chart with build metadata
cat > "${OUTPUT_DIR}/gitops/Chart.yaml" <<EOF
apiVersion: v2
name: ${{ github.repository }}
description: Helm chart for ${{ github.repository }}
type: application
version: 0.1.0
appVersion: "b${BUILD_NUM}"
annotations:
  rrom.build: "b${BUILD_NUM}"
  rrom.git.commit: "${GITHUB_SHA:-unknown}"
  rrom.built.at: "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
EOF

# Generate values.yaml with digest placeholders (filled at release time)
cat > "${OUTPUT_DIR}/gitops/values.yaml" <<EOF
# RROM Build b${BUILD_NUM} - DO NOT EDIT DIRECTLY
# Updated at release time by update-chart-values.sh

image:
  repository: ${HARBOR_REGISTRY:-harbor.ravenhelm.dev}/${HARBOR_PROJECT:-rrom-evidence}/${{ github.repository }}
  tag: "b${BUILD_NUM}"
  digest: ""  # Filled at release: @sha256:...

replicaCount: 1

resources:
  limits:
    cpu: 500m
    memory: 512Mi
  requests:
    cpu: 100m
    memory: 128Mi
EOF

# Generate Kustomization for Argo CD
cat > "${OUTPUT_DIR}/gitops/kustomization.yaml" <<EOF
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization

namespace: production

resources:
  - deployment.yaml
  - service.yaml
  - ingress.yaml

commonLabels:
  rrom/build: "b${BUILD_NUM}"
  rrom/repository: "${{ github.repository }}"
EOF

echo "Rail A (GitOps) complete"

# ============================================================
# RAIL B: Tap (Homebrew)
# ============================================================
echo "=== Building Rail B: Tap ==="

# Example: Build binary and create Homebrew bottle
# Replace with your actual build commands

# Build release binary
# cargo build --release --bin myapp

# Create formula template (inreplace happens at release time)
cat > "${OUTPUT_DIR}/tap/Formula/${{ github.repository }}.rb" <<EOF
class $(echo "${{ github.repository }}" | sed 's/.*\///' | sed 's/-/_/g' | awk '{print toupper(substr($0,1,1)) substr($0,2)}') < Formula
  desc "RROM service: ${{ github.repository }}"
  homepage "https://github.com/${{ github.repository }}"
  version "BUILD_VERSION_PLACEHOLDER"
  license "Apache-2.0"

  on_macos do
    if Hardware::CPU.arm?
      url "BOTTLE_URL_PLACEHOLDER"
      sha256 "BOTTLE_SHA256_PLACEHOLDER"
    end
  end

  def install
    bin.install "$(echo "${{ github.repository }}" | sed 's/.*\///')"
  end

  test do
    system "#{bin}/$(echo "${{ github.repository }}" | sed 's/.*\///')", "--version"
  end
end
EOF

echo "Rail B (Tap) complete"

# ============================================================
# RAIL C: OTA (Firmware/Device)
# ============================================================
echo "=== Building Rail C: OTA ==="

# Example: Create OTA bundle
# Replace with your actual build commands

cat > "${OUTPUT_DIR}/ota/manifest.json" <<EOF
{
  "version": "b${BUILD_NUM}",
  "build_number": ${BUILD_NUM},
  "git_commit": "${GITHUB_SHA:-unknown}",
  "built_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "artifacts": {
    "firmware": {
      "url": "OTA_FIRMWARE_URL_PLACEHOLDER",
      "sha256": "OTA_FIRMWARE_SHA256_PLACEHOLDER",
      "size": 0
    }
  },
  "metadata": {
    "repository": "${{ github.repository }}",
    "build_script": "build-all-rails.sh",
    "got_receipt": "b${BUILD_NUM}.got"
  }
}
EOF

echo "Rail C (OTA) complete"

# ============================================================
# Build manifest (for traceability)
# ============================================================
cat > "${OUTPUT_DIR}/manifest.json" <<EOF
{
  "build_number": ${BUILD_NUM},
  "git_commit": "${GITHUB_SHA:-unknown}",
  "git_ref": "${GITHUB_REF:-unknown}",
  "built_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "builder": "${HOSTNAME:-unknown}",
  "rails": {
    "gitops": "gitops/",
    "tap": "tap/",
    "ota": "ota/"
  },
  "got_receipt": "b${BUILD_NUM}.got"
}
EOF

echo ""
echo "=== Build b${BUILD_NUM} complete ==="
echo "Artifacts in: ${OUTPUT_DIR}"
echo ""
echo "Structure:"
find "${OUTPUT_DIR}" -type f | sort

exit 0