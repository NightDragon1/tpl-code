#!/usr/bin/env bash
# SPDX-FileCopyrightText: __JAHR__ __OWNER__
# SPDX-License-Identifier: __SPDX__
#
# Tests docs-current.sh on example files in a temporary repository.
set -euo pipefail
while IFS= read -r v; do unset "$v"; done < <(env | awk -F= '/^(GIT|GITHUB)_/ { print $1 }')
unset MAINTENANCE
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git init -q -b main "$tmp/r"
cd "$tmp/r"
mkdir -p scripts docs/sub deploy/dockerhub
cp "$here/docs-current.sh" scripts/
fails=0

result() { # name, exit, text in the output; uses $rc and $out
  if [ "$rc" = "$2" ] && grep -qF -- "$3" <<<"$out"; then echo "ok   $1"
  else echo "FAIL $1: exit $rc, want $2 and '$3'"; printf '%s\n' "$out" | sed 's/^/  /'; fails=$((fails + 1)); fi
}
run() { rc=0; out=$(env "${vars[@]}" scripts/docs-current.sh "$@" 2>&1) || rc=$?; }
vars=(-u MAINTENANCE)
red() { # name, text of the page, line of the finding
  printf '%b\n' "$2" >page.md
  run page.md
  result "red: $1" 1 "page.md:$3: "
}
green() { # text of the page
  printf '%b\n' "$1" >page.md
  run page.md
  result "green: $1" 0 'docs-current: 1 files checked, no version markers'
}

red "new" 'Intro.\n\nThe switch (new in 1.4) does it.' 3
red "changed" 'The port (changed in 1.4).' 1
red "new and moved" 'Settings (new in 1.1, moved in 1.4).' 1
red "moved alone" 'The page moved in 1.4.' 1
red "page" '> This page is new in 1.4.' 1
red "parts" 'The parts marked *(new)* are not in 1.3.' 1
red "parts, version in bold" 'The parts marked with a star are not in **1.3**.' 1
red "upper case" '(NEW IN 1.4)' 1
red "a v and three numbers" 'Changed in v1.4.1.' 1
red "the word version" 'New in version 1.4.' 1
red "line break" 'Intro\nwith the switch (new\nin 1.4).' 2
red "line break before the version" 'The switch (new in\n1.4).' 1
red "line break, parts" 'The parts marked (x)\nare not\nin 1.3.' 2
red "quote" '> The switch (new in\n> 1.4).' 1
red "list" '- one\n- two (changed\n  in 1.4)' 2
red "numbered list" '1. one\n2. two (new in 1.4)' 2
red "list in a quote" '> - two (new in\n>   1.4)' 1
red "heading" '# Page\n\n## Backup (new in 1.4)' 3
red "table" '| a | b |\n|---|---|\n| x | new in 1.4 |' 3
red "Windows line ends" 'The switch (new in\r\n1.4).\r' 1
red "last line of a page with a green one" 'TLS 1.3.\nBackup (new in 1.4)' 2

green 'Updating from 1.3'
green '## After the update to 1.4'
green 'Needs TLS 1.3.'
# shellcheck disable=SC2016 # the backticks are Markdown
green '| `1.4` | this release |\n| `1.4.x` | its series |\n| `1.x` or `1` | version 1 |'
green 'The panel needs an agent of 1.5 or newer.'
green 'See [the new proxy](https://github.com/o/p/blob/v1.6/docs/proxy.md).'
green 'image: ghcr.io/o/p:1.6\nimage: ghcr.io/o/p:1.6.x'
green 'Needs Docker 27.1 or newer and PostgreSQL 17.2; the format is new in Docker 28.0.'
green 'What is new\n\nIn 1.4 that is all.'
green '- The port is new\n- in 1.4 of the list'
green '## What is new\nin 1.4'
green 'The session is renew in 1.4 hours.'

# The default: README*.md, docs/ and deploy/dockerhub/, never the CHANGELOG.
rm page.md
run; result "no file at all" 2 'no *.md to check'
echo 'Text.' | tee README.md README.other.md docs/a.md docs/sub/b.md deploy/dockerhub/overview.md >other.md
echo 'x (new in 1.4)' | tee CHANGELOG.md docs/CHANGELOG.md other.md >docs/notes.txt
run; result "default, clean" 0 'docs-current: 5 files checked'
rc=0; out=$(cd docs && ../scripts/docs-current.sh 2>&1) || rc=$?
result "default, from another folder" 0 'docs-current: 5 files checked'
for f in README.md README.other.md docs/a.md docs/sub/b.md deploy/dockerhub/overview.md; do
  echo 'x (new in 1.4)' >"$f"
  run; result "default reads $f" 1 "$f:1: x (new in 1.4)"
  echo 'Text.' >"$f"
done
rm -r deploy; run; result "no deploy/dockerhub" 0 '4 files checked'
mv docs docs.off; run; result "no docs" 0 '2 files checked'
mkdir docs; run; result "empty docs" 0 '2 files checked'
rmdir docs; mv docs.off docs

# Named paths.
run docs; result "a folder" 0 '2 files checked'
run docs README.md; result "a folder and a file" 0 '3 files checked'
run other.md docs; result "a named file with a marker" 1 'other.md:1: '
run docs gone; result "a named path is missing" 2 'gone is missing'
mkdir empty; run docs empty; result "a folder without *.md" 2 'empty has no *.md'
run docs/notes.txt; result "a file that is no *.md" 2 'docs/notes.txt has no *.md'
run CHANGELOG.md; result "the CHANGELOG alone" 2 'CHANGELOG.md has no *.md'
mkdir "a b"; echo 'x (new in 1.4)' >'a b/c=d.md'
run 'a b'; result "blanks in the path" 1 'a b/c=d.md:1: '
rc=0; out=$(cd docs && ../scripts/docs-current.sh sub 2>&1) || rc=$?
result "relative to the current directory" 0 '1 files checked'

# Maintenance: the finding stays visible, exit 0.
echo 'x (new in 1.4)' >README.md
maint() { # name, exit, variables
  local name=$1 want=$2
  shift 2
  vars=(-u MAINTENANCE "$@"); run
  result "$name" "$want" 'README.md:1: x (new in 1.4)'
  vars=(-u MAINTENANCE)
}
maint "main" 1 GITHUB_REF=refs/heads/main
maint "branch maint/1.4.1" 0 GITHUB_REF=refs/heads/maint/1.4.1
maint "tag v1.4.1" 0 GITHUB_REF=refs/tags/v1.4.1
maint "tag v1.4" 1 GITHUB_REF=refs/tags/v1.4
maint "tag v1.4-rc1" 1 GITHUB_REF=refs/tags/v1.4-rc1
maint "pull request from maint/1.4.1" 0 GITHUB_REF=refs/pull/7/merge GITHUB_HEAD_REF=maint/1.4.1
maint "pull request from backmerge/1.4.1" 1 GITHUB_REF=refs/pull/7/merge GITHUB_HEAD_REF=backmerge/1.4.1
maint "MAINTENANCE=1" 0 MAINTENANCE=1
maint "MAINTENANCE empty" 1 MAINTENANCE=
maint "local branch main" 1
git symbolic-ref HEAD refs/heads/maint/1.4.1
maint "local branch maint/1.4.1" 0
maint "the ref of the CI counts before the local branch" 1 GITHUB_REF=refs/tags/v1.4
vars=(-u MAINTENANCE); run gone; result "maintenance, a path is missing" 2 'gone is missing'
[ "$fails" = 0 ] || { echo "$fails failed"; exit 1; }
