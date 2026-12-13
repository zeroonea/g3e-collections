#!/usr/bin/env bash
# Puts files into ONE rolling release (no versioned copies are kept): creates it when missing, else replaces its
# assets (stale ones removed) and updates its notes. The release keeps its URL, so g3e-client's links never break.
#   ci/publish.sh <tag> <title> <notes> [--latest] FILE...
set -euo pipefail
tag="$1"; title="$2"; notes="$3"; shift 3
latest=false
if [ "${1:-}" = --latest ]; then latest=true; shift; fi
if gh release view "$tag" >/dev/null 2>&1; then
  gh release upload "$tag" "$@" --clobber
  keep=" $(for f in "$@"; do basename "$f"; done | tr '\n' ' ') "
  for a in $(gh release view "$tag" --json assets -q '.assets[].name'); do
    case "$keep" in *" $a "*) ;; *) gh release delete-asset "$tag" "$a" --yes ;; esac
  done
  gh release edit "$tag" --title "$title" --notes "$notes" --prerelease=$([ $latest = true ] && echo false || echo true) \
    $([ $latest = true ] && echo --latest)
else
  if [ $latest = true ]; then
    gh release create "$tag" "$@" --target "$GITHUB_SHA" --title "$title" --notes "$notes" --latest
  else
    gh release create "$tag" "$@" --target "$GITHUB_SHA" --title "$title" --notes "$notes" --prerelease --latest=false
  fi
fi
