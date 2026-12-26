#!/usr/bin/env bash
# SPDX-FileCopyrightText: __JAHR__ __OWNER__
# SPDX-License-Identifier: __SPDX__
#
# Version rules of the release workflows:  release-version.sh TAG
# Versions: X.Y, X.Y-rcN and the maintenance release X.Y.Z (Z >= 1).
# Prints version=, rc=, prerelease= (RC or 0.x), newest= (no higher final release)
# and image_tags=: the version itself, which is never moved, and for a final version
# from 1.0 on the moving tags: X.Y.x always, X.x and X only without a higher final
# release in X, latest only without a higher one at all. So 1.4.1 after 1.5 moves 1.4.x alone.
# A final version needs its section in CHANGELOG.md. X.Y.Z also needs its predecessor
# (X.Y or X.Y.Z-1), no higher release in X.Y, and X.Y must be one of the two newest
# series: older ones get no maintenance. From 1.0 on its CHANGELOG section starts with why it
# exists: "Maintenance release for X.Y: ...", in the older series with "Please consider using
# the latest release." Without it the script fails; in the run of a tag, which nobody can set
# again, it only warns. Releases are the v* tags of the work tree:
# the checkout needs them all (fetch-depth: 0).
set -euo pipefail
die() { echo "::error::$*" >&2; exit 1; }
[ $# -eq 1 ] || die "usage: release-version.sh TAG"
tag=$1
ver=${tag#v}
[[ "$ver" =~ ^[0-9]+\.[0-9]+(\.[1-9][0-9]*|-rc[0-9]+)?$ ]] || die "tag scheme violated: $tag"
rc=false; [[ "$ver" == *-rc* ]] && rc=true
pre=$rc;  [[ "$ver" == 0.* ]] && pre=true
tags=$ver
if [ "$pre" = false ]; then
  grep -qxF "## $ver" CHANGELOG.md || die "no section '## $ver' in CHANGELOG.md"
  IFS=. read -r major minor _ <<<"$ver"
fi
# Final releases are X.Y and X.Y.Z, 0.x included; the own version counts too.
releases=$(git tag -l 'v*')
finals=$( { sed -nE 's/^v([0-9]+\.[0-9]+(\.[1-9][0-9]*)?)$/\1/p' <<<"$releases"; [ "$rc" = true ] || echo "$ver"; } |
  sort -uV)
highest() { grep -E "^$1" <<<"$finals" | tail -n 1; }
newest=false
if [ "$rc" = false ] && [ "$(highest '')" = "$ver" ]; then newest=true; fi
if [ "$pre" = false ]; then
  if [ "$(highest "$major\\.$minor(\\.|\$)")" = "$ver" ]; then tags="$tags $major.$minor.x"; fi
  if [ "$(highest "$major\\.")" = "$ver" ]; then tags="$tags $major.x $major"; fi
  if [ "$newest" = true ]; then tags="$tags latest"; fi
fi
if [[ "$ver" =~ ^([0-9]+\.[0-9]+)\.([0-9]+)$ ]]; then
  line=${BASH_REMATCH[1]} z=${BASH_REMATCH[2]}
  previous=$line; [ "$z" = 1 ] || previous=$line.$((z - 1))
  grep -qxF "v$previous" <<<"$releases" || die "$ver: the predecessor v$previous is missing"
  top=$(highest "${line//./\\.}(\\.|\$)")
  [ "$top" = "$ver" ] || die "$ver: the higher release v$top exists"
  grep -qxF "$line" < <(grep -oE '^[0-9]+\.[0-9]+' <<<"$finals" | sort -uV | tail -n 2) ||
    die "$ver: only the two newest series get maintenance releases"
  if [ "$pre" = false ]; then
    # The first paragraph of the section, on one line.
    intro=$(awk -v h="## $ver" '$0 == h { f = 1; next } !f { next } /^#/ { exit } NF { p = p $0 " "; next } p { exit } END { print p }' CHANGELOG.md)
    want=
    [[ "$intro" == "Maintenance release for $line: "?* ]] || want="Maintenance release for $line: <reason>."
    [ "$newest" = true ] || [[ "$intro" == *"Please consider using the latest release."* ]] ||
      want="${want:+$want }Please consider using the latest release."
    if [ -n "$want" ]; then
      msg="CHANGELOG.md, section $ver: the first paragraph lacks '$want'"
      [ "${GITHUB_REF_TYPE:-}" = tag ] || die "$msg"
      echo "::warning::$msg" >&2
    fi
  fi
fi
printf 'version=%s\nrc=%s\nprerelease=%s\nnewest=%s\nimage_tags=%s\n' "$ver" "$rc" "$pre" "$newest" "$tags"
