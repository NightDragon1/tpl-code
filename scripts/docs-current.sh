#!/usr/bin/env bash
# SPDX-FileCopyrightText: __JAHR__ __OWNER__
# SPDX-License-Identifier: __SPDX__
#
# The user documentation describes only the current release; since when something
# exists is only in the CHANGELOG. Finds version markers such as "(new in 1.4)",
# "changed in 1.4", "moved in 1.4" and "are not in 1.3", also across a line break.
#   docs-current.sh              README*.md, docs/ and deploy/dockerhub/ of this repository
#   docs-current.sh PATH...      these files or folders, relative to the current directory
# CHANGELOG*.md is never checked. Prints file:line: text for each finding.
# Exit 0 clean, 1 findings, 2 nothing to check: a named path is missing or has no *.md.
# Maintenance: the release comes from the old tag, whose documentation still has its
# markers; there findings only warn. It is one with MAINTENANCE=1, on maint/** (in the
# CI the branch or the head of the pull request, else the local branch) and on a tag
# vX.Y.Z. A tag vX.Y or vX.Y-rcN stays strict.
set -euo pipefail
die() { echo "::error::docs-current: $*" >&2; exit 2; }

paths=("$@")
if [ $# -eq 0 ]; then
  cd "$(dirname "$0")/.."
  shopt -s nullglob
  paths=(README*.md)
  shopt -u nullglob
  for p in docs deploy/dockerhub; do [ ! -d "$p" ] || paths+=("$p"); done
fi

files=()
for p in "${paths[@]}"; do
  [ -e "$p" ] || die "$p is missing"
  found=$(find -H "$p" -type f -name '*.md' ! -name 'CHANGELOG*.md' | LC_ALL=C sort)
  if [ -n "$found" ]; then
    mapfile -t -O "${#files[@]}" files <<<"$found"
  elif [ $# -gt 0 ]; then
    die "$p has no *.md to check"
  fi
done
[ "${#files[@]}" -gt 0 ] || die "no *.md to check"

maintenance=false
if [ "${MAINTENANCE:-}" = 1 ] || [[ "${GITHUB_HEAD_REF:-}" == maint/* ]]; then
  maintenance=true
elif [ -n "${GITHUB_REF:-}" ]; then
  if [[ "$GITHUB_REF" =~ ^refs/(heads/maint/.+|tags/v[0-9]+\.[0-9]+\.[0-9]+)$ ]]; then maintenance=true; fi
elif [[ "$(git symbolic-ref -q --short HEAD 2>/dev/null || true)" == maint/* ]]; then
  maintenance=true
fi

# Joins the lines of a paragraph or list item (quote marks and emphasis removed), finds
# the markers in it and prints the line where each one starts.
markers() { # file
  name=$1 LC_ALL=C awk '
    function flush(   rest, pos, i, at) {
      rest = text; pos = 0
      while (match(rest, marker)) {
        at = pos + RSTART + 1   # behind the character before the marker
        for (i = n; i > 1 && start[i] > at; i--) ;
        if (!(nr[i] in seen)) { seen[nr[i]]; print ENVIRON["name"] ":" nr[i] ": " line[i] }
        pos += RSTART + RLENGTH - 1; rest = substr(rest, RSTART + RLENGTH)
      }
      text = ""; n = 0
    }
    BEGIN {
      marker = "[^a-z0-9](new|changed|moved|(is|are) not) in ((version|release) )?v?[0-9]+[.][0-9]"
    }
    {
      sub(/\r$/, ""); shown = $0; sub(/^[ \t]+/, "", shown)
      t = tolower($0); sub(/^[ \t>]+/, "", t); gsub(/[*_`[]/, "", t)
      gsub(/[ \t]+/, " ", t); sub(/^ /, "", t); sub(/ $/, "", t)
      s = $0; sub(/^[ \t>]+/, "", s)
      heading = s ~ /^#+[ \t]/
      if (s == "" || heading || s ~ /^([-*+]|[0-9]+[.)])[ \t]/) flush()
      if (s == "") next
      n++; nr[n] = NR; line[n] = shown; start[n] = length(text) + 2
      text = text " " t
      if (heading) flush()
    }
    END { flush() }' <"$1"
}

findings=0
for f in "${files[@]}"; do
  out=$(markers "$f")
  [ -n "$out" ] || continue
  printf '%s\n' "$out"
  findings=$((findings + $(wc -l <<<"$out")))
done
if [ "$findings" = 0 ]; then
  echo "docs-current: ${#files[@]} files checked, no version markers"
elif [ "$maintenance" = true ]; then
  echo "::warning::docs-current: $findings version markers in the documentation, allowed on a maintenance release"
else
  echo "::error::docs-current: $findings version markers (lines above); describe only the current release, since when is for the CHANGELOG" >&2
  exit 1
fi
