#!/usr/bin/env bash
# SPDX-FileCopyrightText: __JAHR__ __OWNER__
# SPDX-License-Identifier: __SPDX__
#
# Version rules of the release workflows:  release-version.sh TAG
# Versions: X.Y, X.Y-rcN and the maintenance release X.Y.Z (Z >= 1).
# Prints version=, rc=, prerelease= (RC or 0.x) and image_tags=: the version
# itself, which is never moved, and for a final version from 1.0 on the moving
# tags X.Y.x and X.x. A final version needs its section in CHANGELOG.md.
# X.Y.Z also needs its predecessor (X.Y or X.Y.Z-1) and no higher final
# release, or the moving tags would go back to an older state. Releases are the
# v* tags of the work tree: the checkout needs them all (fetch-depth: 0).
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
  tags="$ver $major.$minor.x $major.x"
fi
if [[ "$ver" =~ ^([0-9]+\.[0-9]+)\.([0-9]+)$ ]]; then
  line=${BASH_REMATCH[1]} z=${BASH_REMATCH[2]}
  previous=$line; [ "$z" = 1 ] || previous=$line.$((z - 1))
  releases=$(git tag -l 'v*')
  grep -qxF "v$previous" <<<"$releases" || die "$ver: the predecessor v$previous is missing"
  # Final releases are X.Y and X.Y.Z, 0.x included.
  newest=$( { sed -nE 's/^v([0-9]+\.[0-9]+(\.[1-9][0-9]*)?)$/\1/p' <<<"$releases"; echo "$ver"; } |
    sort -V | tail -n 1)
  [ "$newest" = "$ver" ] || die "$ver: the higher release v$newest exists"
fi
printf 'version=%s\nrc=%s\nprerelease=%s\nimage_tags=%s\n' "$ver" "$rc" "$pre" "$tags"
