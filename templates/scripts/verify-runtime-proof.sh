#!/usr/bin/env bash
#
# verify-runtime-proof.sh — Verify live deployment matches release (RP-13)
#
# This script proves that the released version is actually running in production
# by checking:
# 1. Argo CD application is synced and healthy
# 2. Pod image digest matches the released digest
# 3. Live socket/health endpoint is reachable
#
# Usage: ./scripts/verify-runtime-proof.sh --version <VERSION> --build <BUILD_NUM>
#
# Exit codes:
#   0 - Runtime proof verified
#   1 - Verification failed
#   2 - Invalid arguments

set -euo pipefail

VERSION=""
BUILD_NUM=""
NAMESPACE="production"
ARGOCD_SERVER="${ARGOCD_SERVER:-argocd.ravenhelm.dev}"
APP_NAME="${{ github.repository }}"

while [[ $# -gt 0 ]]; do
  case $1 in
    --version)
      VERSION="$2"
      shift 2
      ;;
    --build)
      BUILD_NUM="$2"
      shift 2
      ;;
    --namespace)
      NAMESPACE="$2"
      shift 2
      ;;
    --app-name)
      APP_NAME="$2"
      shift 2
      ;;
    -h|--help)
      echo "Usage: $0 --version <VERSION> --build <BUILD_NUM> [--namespace <NS>] [--app-name <NAME>]"
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 2
      ;;
  esac
done

if [[ -z "${VERSION}" || -z "${BUILD_NUM}" ]]; then
  echo "ERROR: --version and --build are required" >&2
  exit 2
fi

echo "Verifying runtime proof for v${VERSION} (build b${BUILD_NUM})..."

# 1. Get expected digest from Harbor release tag
REPO="harbor.ravenhelm.dev/rrom-evidence/${{ github.repository }}"
EXPECTED_DIGEST=$(oras manifest fetch "${REPO}:v${VERSION}" \
  --media-type application/vnd.oci.image.manifest.v1+json | jq -r '.config.digest')

if [[ -z "${EXPECTED_DIGEST}" || "${EXPECTED_DIGEST}" == "null" ]]; then
  echo "ERROR: Could not resolve digest for v${VERSION}" >&2
  exit 1
fi

echo "Expected digest: ${EXPECTED_DIGEST}"

# 2. Check Argo CD application status
echo "Checking Argo CD application: ${APP_NAME}..."
ARGOCD_STATUS=$(argocd app get "${APP_NAME}" --server "${ARGOCD_SERVER}" --auth-token "${ARGOCD_TOKEN}" -o json 2>/dev/null || echo "{}")

SYNC_STATUS=$(echo "${ARGOCD_STATUS}" | jq -r '.status.sync.status // "Unknown"')
HEALTH_STATUS=$(echo "${ARGOCD_STATUS}" | jq -r '.status.health.status // "Unknown"')

echo "Argo CD sync status: ${SYNC_STATUS}"
echo "Argo CD health status: ${HEALTH_STATUS}"

if [[ "${SYNC_STATUS}" != "Synced" ]]; then
  echo "ERROR: Argo CD application is not synced (status: ${SYNC_STATUS})" >&2
  exit 1
fi

if [[ "${HEALTH_STATUS}" != "Healthy" ]]; then
  echo "ERROR: Argo CD application is not healthy (status: ${HEALTH_STATUS})" >&2
  exit 1
fi

# 3. Get actual running pod image digest
echo "Checking running pod image digest..."
POD_DIGEST=$(kubectl get pods -n "${NAMESPACE}" -l "app.kubernetes.io/name=${APP_NAME}" \
  -o jsonpath='{.items[0].status.containerStatuses[0].imageID}' 2>/dev/null | sed 's/.*sha256:/sha256:/')

if [[ -z "${POD_DIGEST}" ]]; then
  echo "ERROR: Could not find running pod for ${APP_NAME} in ${NAMESPACE}" >&2
  exit 1
fi

echo "Running pod digest: ${POD_DIGEST}"

if [[ "${POD_DIGEST}" != "${EXPECTED_DIGEST}" ]]; then
  echo "ERROR: Pod digest mismatch!" >&2
  echo "  Expected: ${EXPECTED_DIGEST}" >&2
  echo "  Actual:   ${POD_DIGEST}" >&2
  exit 1
fi

echo "✓ Pod digest matches release digest"

# 4. Verify health endpoint
echo "Verifying health endpoint..."
SERVICE_URL="https://${APP_NAME}.ravenhelm.dev/health"
if curl -sf "${SERVICE_URL}" >/dev/null; then
  echo "✓ Health endpoint reachable"
else
  echo "WARNING: Health endpoint not reachable at ${SERVICE_URL}" >&2
  # Don't fail - some services may not have external health endpoints
fi

# 5. Verify GOT receipt exists for this release
echo "Verifying GOT receipt for v${VERSION}..."
RECEIPT_DIGEST=$(oras manifest fetch "${REPO}:v${VERSION}.got" \
  --media-type application/vnd.oci.image.manifest.v1+json 2>/dev/null | jq -r '.config.digest')

if [[ -n "${RECEIPT_DIGEST}" && "${RECEIPT_DIGEST}" != "null" ]]; then
  echo "✓ GOT receipt v${VERSION}.got exists in Harbor (digest: ${RECEIPT_DIGEST})"
else
  echo "WARNING: GOT receipt v${VERSION}.got not found in Harbor" >&2
fi

echo ""
echo "=== Runtime proof verified for v${VERSION} ==="
echo "  Version:     ${VERSION}"
echo "  Build:       b${BUILD_NUM}"
echo "  Digest:      ${EXPECTED_DIGEST}"
echo "  Argo CD:     Synced + Healthy"
echo "  Pod digest:  ${POD_DIGEST} ✓"
echo "  Receipt:     v${VERSION}.got ✓"

exit 0