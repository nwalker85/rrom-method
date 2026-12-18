#!/usr/bin/env bash
#
# harbor-artifact.sh — Harbor artifact management for RROM
#
# Provides high-level operations for managing RROM artifacts in Harbor:
# - Get digest by tag
# - Retag artifact (create new tag pointing to existing digest)
# - List tags with filtering
# - Delete tags
#
# Usage: ./scripts/harbor-artifact.sh <command> [args]
#
# Commands:
#   digest <tag>           - Get digest for a tag
#   retag <digest> <tag>   - Create new tag pointing to digest
#   tags <repo> [pattern]  - List tags for repository
#   delete <repo> <tag>    - Delete a tag
#
# Environment:
#   HARBOR_REGISTRY        - Harbor registry (default: harbor.ravenhelm.dev)
#   HARBOR_PROJECT         - Harbor project (default: rrom-evidence)
#   HARBOR_USER            - Harbor username
#   HARBOR_PASS            - Harbor password

set -euo pipefail

REGISTRY="${HARBOR_REGISTRY:-harbor.ravenhelm.dev}"
PROJECT="${HARBOR_PROJECT:-rrom-evidence}"

if [[ -z "${HARBOR_USER:-}" || -z "${HARBOR_PASS:-}" ]]; then
  echo "ERROR: HARBOR_USER and HARBOR_PASS must be set" >&2
  exit 1
fi

AUTH=$(echo -n "${HARBOR_USER}:${HARBOR_PASS}" | base64)

usage() {
  cat <<EOF
Usage: $0 <command> [args]

Commands:
  digest <repo> <tag>           Get digest for a tag
  retag <repo> <digest> <tag>   Create new tag pointing to digest
  tags <repo> [pattern]         List tags for repository (optional grep pattern)
  delete <repo> <tag>           Delete a tag

Environment:
  HARBOR_REGISTRY   Harbor registry (default: harbor.ravenhelm.dev)
  HARBOR_PROJECT    Harbor project (default: rrom-evidence)
  HARBOR_USER       Harbor username (required)
  HARBOR_PASS       Harbor password (required)
EOF
}

get_digest() {
  local repo="$1"
  local tag="$2"
  
  oras manifest fetch "${REGISTRY}/${PROJECT}/${repo}:${tag}" \
    --media-type application/vnd.oci.image.manifest.v1+json 2>/dev/null | \
    jq -r '.config.digest'
}

retag() {
  local repo="$1"
  local digest="$2"
  local tag="$3"
  
  curl -sS -X POST "https://${REGISTRY}/api/v2.0/projects/${PROJECT}/repositories/${repo}/artifacts/${digest}/tags" \
    -H "Authorization: Basic ${AUTH}" \
    -H "Content-Type: application/json" \
    -d "{\"name\": \"${tag}\"}" | jq .
}

list_tags() {
  local repo="$1"
  local pattern="${2:-}"
  
  oras repo tags "${REGISTRY}/${PROJECT}/${repo}" 2>/dev/null | \
  { [[ -n "${pattern}" ]] && grep -E "${pattern}" || cat; }
}

delete_tag() {
  local repo="$1"
  local tag="$2"
  
  local digest
  digest=$(get_digest "${repo}" "${tag}")
  
  if [[ -z "${digest}" || "${digest}" == "null" ]]; then
    echo "ERROR: Tag ${tag} not found in ${repo}" >&2
    exit 1
  fi
  
  curl -sS -X DELETE "https://${REGISTRY}/api/v2.0/projects/${PROJECT}/repositories/${repo}/artifacts/${digest}/tags/${tag}" \
    -H "Authorization: Basic ${AUTH}" >/dev/null
  
  echo "Deleted tag ${tag} from ${repo}"
}

# Main command dispatch
COMMAND="${1:-}"

case "${COMMAND}" in
  digest)
    if [[ $# -ne 3 ]]; then
      usage
      exit 2
    fi
    get_digest "$2" "$3"
    ;;
  retag)
    if [[ $# -ne 4 ]]; then
      usage
      exit 2
    fi
    retag "$2" "$3" "$4"
    ;;
  tags)
    if [[ $# -lt 2 ]]; then
      usage
      exit 2
    fi
    list_tags "$2" "${3:-}"
    ;;
  delete)
    if [[ $# -ne 3 ]]; then
      usage
      exit 2
    fi
    delete_tag "$2" "$3"
    ;;
  *)
    usage
    exit 2
    ;;
esac