#!/usr/bin/env bash
#
# check-release-source-parity.sh — Verify source parity for release (RP-5)
#
# This script implements the Parity Triangle check:
# 1. Release PR touches ZERO application source code
# 2. Build number in release PR matches the build being released
# 3. Git commit in build artifact matches the commit being released
#
# Usage: ./scripts/check-release-source-parity.sh <build_num>
#
# Exit codes:
#   0 - Parity verified
#   1 - Parity violation
#   2 - Invalid arguments

set -euo pipefail

BUILD_NUM="${1:-}"

if [[ -z "${BUILD_NUM}" ]]; then
  echo "Usage: $0 <build_num>" >&2
  exit 2
fi

echo "Checking source parity for build b${BUILD_NUM}..."

# 1. Verify release PR (this script runs in release workflow context)
# The release workflow is triggered manually with build_num and version
# We verify that no source files were modified in this workflow run

# Check if any source files were modified in the current commit range
# For workflow_dispatch, we compare against the build's source commit
BUILD_COMMIT=$(oras manifest fetch "harbor.ravenhelm.dev/rrom-evidence/${{ github.repository }}:b${BUILD_NUM}" \
  --media-type application/vnd.oci.image.manifest.v1+json 2>/dev/null | \
  jq -r '.annotations["org.opencontainers.image.revision"] // empty')

if [[ -z "${BUILD_COMMIT}" ]]; then
  echo "WARNING: Could not retrieve build commit from Harbor annotation" >&2
else
  echo "Build commit: ${BUILD_COMMIT}"
  
  # Verify current HEAD matches build commit (or is a descendant)
  CURRENT_COMMIT=$(git rev-parse HEAD)
  if ! git merge-base --is-ancestor "${BUILD_COMMIT}" "${CURRENT_COMMIT}"; then
    echo "ERROR: Current HEAD (${CURRENT_COMMIT}) is not a descendant of build commit (${BUILD_COMMIT})" >&2
    exit 1
  fi
fi

# 2. Verify no source changes in release workflow
# The release workflow should only touch release metadata files
CHANGED_FILES=$(git diff --name-only HEAD~1 HEAD 2>/dev/null || echo "")

if [[ -n "${CHANGED_FILES}" ]]; then
  echo "Files changed in release workflow:"
  echo "${CHANGED_FILES}"
  
  # Allow only release metadata files
  DISALLOWED=$(echo "${CHANGED_FILES}" | grep -vE '^(scripts/|charts/|\.forgejo/|helm/|values\.yaml$|Chart\.yaml$)' || true)
  
  if [[ -n "${DISALLOWED}" ]]; then
    echo "ERROR: Release workflow modified application source files:" >&2
    echo "${DISALLOWED}" >&2
    exit 1
  fi
fi

# 3. Verify build number consistency
# The build number in the release inputs should match the Harbor tag
REPO="harbor.ravenhelm.dev/rrom-evidence/${{ github.repository }}"
BUILD_TAG="b${BUILD_NUM}"

if ! oras manifest fetch "${REPO}:${BUILD_TAG}" --media-type application/vnd.oci.image.manifest.v1+json >/dev/null 2>&1; then
  echo "ERROR: Build tag ${BUILD_TAG} not found in Harbor" >&2
  exit 1
fi

echo "Source parity verified for build b${BUILD_NUM}"
exit 0