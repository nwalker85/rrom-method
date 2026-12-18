#!/usr/bin/env bash
#
# publish-helm-chart.sh — Publish OCI Helm chart to platform-gitops (RP-9)
#
# This script packages the Helm chart as an OCI artifact and pushes it
# to the platform-gitops Harbor project for Argo CD consumption.
#
# Usage: ./scripts/publish-helm-chart.sh <VERSION>
#
# Exit codes:
#   0 - Success
#   1 - Publish failed
#   2 - Invalid arguments

set -euo pipefail

VERSION="${1:-}"

if [[ -z "${VERSION}" ]]; then
  echo "Usage: $0 <VERSION>" >&2
  exit 2
fi

CHART_DIR="./artifacts/gitops"
REGISTRY="${HARBOR_REGISTRY:-harbor.ravenhelm.dev}"
PROJECT="${PLATFORM_GITOPS_PROJECT:-platform-gitops}"
REPO="${{ github.repository }}"

echo "Publishing Helm chart v${VERSION} to ${REGISTRY}/${PROJECT}/${REPO}..."

# Verify chart directory exists
if [[ ! -f "${CHART_DIR}/Chart.yaml" ]]; then
  echo "ERROR: Chart.yaml not found at ${CHART_DIR}" >&2
  exit 1
fi

# Package chart
TEMP_DIR=$(mktemp -d)
helm package "${CHART_DIR}" --destination "${TEMP_DIR}" --version "${VERSION}" --app-version "${VERSION}"

CHART_FILE=$(find "${TEMP_DIR}" -name "*.tgz" | head -1)
if [[ -z "${CHART_FILE}" ]]; then
  echo "ERROR: Helm package failed" >&2
  exit 1
fi

echo "Packaged chart: ${CHART_FILE}"

# Push to Harbor as OCI artifact
oras push "${REGISTRY}/${PROJECT}/${REPO}:${VERSION}" \
  --artifact-type application/vnd.cncf.helm.chart.content.v1+tar+gzip \
  "${CHART_FILE}"

# Also tag as latest for convenience
DIGEST=$(oras manifest fetch "${REGISTRY}/${PROJECT}/${REPO}:${VERSION}" \
  --media-type application/vnd.oci.image.manifest.v1+json | jq -r '.config.digest')

curl -X POST "https://${REGISTRY}/api/v2.0/projects/${PROJECT}/repositories/${REPO}/artifacts/${DIGEST}/tags" \
  -H "Authorization: Basic $(echo -n "${HARBOR_USER}:${HARBOR_PASS}" | base64)" \
  -H "Content-Type: application/json" \
  -d '{"name": "latest"}'

# Cleanup
rm -rf "${TEMP_DIR}"

echo "Helm chart v${VERSION} published to ${REGISTRY}/${PROJECT}/${REPO}:${VERSION}"
echo "Also tagged as :latest"

exit 0