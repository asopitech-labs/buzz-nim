#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
workflow="$repo_root/.github/workflows/signed-macos-canary.yml"

grep -Fq 'workflow_dispatch:' "$workflow"
# The literal GitHub expression is the contract we are checking.
# shellcheck disable=SC2016
grep -Fq 'SOURCE_REF: ${{ github.ref }}' "$workflow"
grep -Fq '"refs/heads/main"' "$workflow"
grep -Fq 'contents: read' "$workflow"
grep -Fq 'id-token: write' "$workflow"
grep -Fq 'block/apple-codesign-action@' "$workflow"
grep -Fq '"createUpdaterArtifacts": false' "$workflow"
# Artifact uploads are banned in this fork (owner order 2026-12-21); the
# canary DMG is published as a per-run DRAFT release instead. The boundary
# that matters is unchanged: draft-only, canary-tagged, never the versioned
# or updater release.
grep -Fq 'tag="canary-macos-${GITHUB_RUN_ID}"' "$workflow"
grep -Fq 'gh release create "$tag" --draft' "$workflow"
if grep -Eq 'upload-artifact|download-artifact' "$workflow"; then
  echo "signed canary workflow regained an artifact upload" >&2
  exit 1
fi

if grep -Eq 'gh release upload|gh release edit|--draft=false|buzz-desktop-latest|latest\.json|TAURI_SIGNING_PRIVATE_KEY|verify-release-ref\.sh|refs/tags/' "$workflow"; then
  echo "signed canary workflow gained a publishing capability beyond the draft canary" >&2
  exit 1
fi

on_block=$(
  awk '
    /^on:$/ { in_on = 1; next }
    in_on && /^[^[:space:]#]/ { exit }
    in_on && NF && $0 !~ /^[[:space:]]*#/ {
      gsub(/[[:space:]]/, "")
      print
    }
  ' "$workflow"
)
if [[ "$on_block" != "workflow_dispatch:" ]]; then
  echo "signed canary workflow must have workflow_dispatch as its only trigger" >&2
  printf 'found on block:\n%s\n' "$on_block" >&2
  exit 1
fi

echo "signed canary contract passed"
