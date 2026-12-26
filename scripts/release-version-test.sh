#!/usr/bin/env bash
# SPDX-FileCopyrightText: __JAHR__ __OWNER__
# SPDX-License-Identifier: __SPDX__
#
# Tests release-version.sh in a throwaway repository: the version rule, the
# image tags, the protection against going back and the two maintained series.
set -euo pipefail
# No git setting of the caller reaches the test repository.
while IFS= read -r v; do unset "$v"; done < <(env | awk -F= '/^GIT_/ { print $1 }')
script=$(cd "$(dirname "$0")" && pwd)/release-version.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
git init -q .
git -c user.name=test -c user.email=test@example.org -c commit.gpgsign=false \
  commit -q --allow-empty -m test
unset GITHUB_REF_TYPE   # the CI of a release runs on a tag, where the script only warns
# Every maintenance release from 1.0 on with its introduction, wrapped over two lines.
for v in 0.3 0.3.1 1.3.1 1.4 1.4.1 1.4.2 1.4.3 1.4.10 1.5 1.5.1 1.40 2.0; do
  printf '## %s\n\n' "$v"
  case $v in 0.*) ;; *.*.*) printf 'Maintenance release for %s: outdated libraries.\nPlease consider using the latest release.\n\n' "${v%.*}" ;; esac
  printf '### Changed\n- Something.\n\n'
done >CHANGELOG.md
fails=0

# releases TAG...: exactly these tags exist.
releases() {
  git tag -l | xargs -r git tag -d >/dev/null
  local t
  for t in "$@"; do git -c tag.gpgsign=false -c tag.forceSignAnnotated=false tag "$t"; done
}

# expect TAG RC TEXT: exit code of the script and a text in its output.
expect() {
  local out rc=0
  out=$("$script" "$1" 2>&1) || rc=$?
  if [ "$rc" = "$2" ] && grep -qF -- "$3" <<<"$out"; then
    echo "ok   $1: ${3}"
  else
    echo "FAIL $1: exit $rc, want $2 and '$3'"; printf '  %s\n' "$out"; fails=$((fails + 1))
  fi
}

# tags TAG LIST: exactly these image tags.
tags() {
  local got
  got=$("$script" "$1" | sed -n 's/^image_tags=//p') || got=error
  if [ "$got" = "$2" ]; then echo "ok   $1: tags $got"; else echo "FAIL $1: tags '$got', want '$2'"; fails=$((fails + 1)); fi
}

echo "== version rule"
releases v1.4
expect v1.4 0 'version=1.4'
expect v1.4-rc1 0 'rc=true'
expect v1.4.1 0 'version=1.4.1'
for bad in v1.4.0 v1.4.1-rc1 v1.4.1.1 v1.4.01 v1 latest; do expect "$bad" 1 'tag scheme violated'; done
expect v1.6 1 "no section '## 1.6'"
expect v1.6-rc1 0 'prerelease=true'

echo "== image tags"
releases v1.4
tags v0.9 '0.9'
tags v1.4-rc1 '1.4-rc1'
tags v1.4 '1.4 1.4.x 1.x 1 latest'
tags v1.4.1 '1.4.1 1.4.x 1.x 1 latest'
tags v1.5 '1.5 1.5.x 1.x 1 latest'
expect v1.4-rc1 0 'newest=false'
expect v1.5 0 'newest=true'
releases v0.3
tags v0.3 '0.3'
expect v0.3 0 'newest=true'
# The older series: only its own moving tag.
releases v1.4 v1.5
tags v1.4.1 '1.4.1 1.4.x'
expect v1.4.1 0 'newest=false'
releases v1.4 v1.4.1 v1.5 v1.5.1
tags v1.4.2 '1.4.2 1.4.x'
tags v1.5.1 '1.5.1 1.5.x 1.x 1 latest'
# Across a major version: 1.x and 1 stay with the highest 1, latest with 2.0.
releases v1.4 v1.5 v2.0
tags v1.5.1 '1.5.1 1.5.x 1.x 1'
tags v2.0 '2.0 2.0.x 2.x 2 latest'
# Numbers, not text: 1.40 is no 1.4, and 1.4.10 is above 1.4.9.
releases v1.4 v1.40
tags v1.4.1 '1.4.1 1.4.x'
tags v1.40 '1.40 1.40.x 1.x 1 latest'
releases v1.4 v1.4.8 v1.4.9
tags v1.4.10 '1.4.10 1.4.x 1.x 1 latest'
# A final version built again after a higher one takes no moving tag back.
releases v1.4 v1.4.1 v1.5
tags v1.4 '1.4'

echo "== no going back"
releases
expect v1.4.1 1 'predecessor v1.4 is missing'
releases v1.4
expect v1.4.2 1 'predecessor v1.4.1 is missing'
releases v1.4 v1.4.1 v1.4.2 v1.5-rc1
expect v1.4.2 0 'version=1.4.2'   # the own tag and an RC are no higher release
releases v1.3 v1.4 v1.4.1 v1.5
expect v1.4.2 0 'version=1.4.2'   # the second newest series
expect v1.3.1 1 'only the two newest series'
releases v1.4 v1.4.1 v1.4.2 v1.4.3
expect v1.4.2 1 'higher release v1.4.3'
releases v0.3 v0.4
expect v0.3.1 0 'newest=false'
releases v0.3 v0.4 v0.5
expect v0.3.1 1 'only the two newest series'
releases v0.3 v0.4-rc1
expect v0.3.1 0 'prerelease=true'
tags v0.3.1 '0.3.1'
releases v1.4 v1.5
tags v1.5.1 '1.5.1 1.5.x 1.x 1 latest'

echo "== introduction of a maintenance release"
section() { printf '## 1.4.1\n\n%s\n\n### Fixed\n- Maintenance release for 1.4: not here. Please consider using the latest release.\n' "$1" >CHANGELOG.md; }
releases v1.4
section 'Maintenance release for 1.4: security fixes.'
expect v1.4.1 0 'newest=true'
for bad in '' 'Security fixes.' 'Maintenance release for 1.4:' 'Maintenance release for 1.3: security fixes.'; do
  section "$bad"
  expect v1.4.1 1 "lacks 'Maintenance release for 1.4: <reason>.'"
done
GITHUB_REF_TYPE=tag expect v1.4.1 0 '::warning::CHANGELOG.md, section 1.4.1'
GITHUB_REF_TYPE=tag tags v1.4.1 '1.4.1 1.4.x 1.x 1 latest'
releases v1.4 v1.5
section 'Maintenance release for 1.4: security fixes.'
expect v1.4.1 1 "lacks 'Please consider using the latest release.'"
section 'Maintenance release for 1.4: security fixes. Please consider using the latest release.'
expect v1.4.1 0 'newest=false'

[ "$fails" = 0 ] || { echo "$fails failed"; exit 1; }
