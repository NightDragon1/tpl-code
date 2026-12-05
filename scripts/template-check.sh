#!/usr/bin/env bash
# SPDX-FileCopyrightText: __JAHR__ __OWNER__
# SPDX-License-Identifier: __SPDX__
#
# Template only; removed from every project it makes. Simulates
# new-project.sh --local or --github on a copy of this repository with test
# values (scripts/template-fill.sh, the same script new-project.sh runs), then
# runs in the result: make lint test acceptance and
# scripts/dockerhub-describe-test.sh, and checks the layout of the mode.
#   scripts/template-check.sh local|github
# Needs yq v4 (mikefarah) for local. Never pushes; the copy is deleted.
set -euo pipefail
die() { echo "FAIL: $*" >&2; exit 1; }
[ $# -eq 1 ] || die "usage: template-check.sh local|github"
mode=$1
case $mode in
  local) forge=forgejo; image=dockerreg.services.shgnet:11001/example/demo-app ;;
  github) forge=github; image=docker.io/example/demo-app ;;
  *) die "mode must be local or github" ;;
esac
# No git setting of the caller reaches the copy.
while IFS= read -r v; do unset "$v"; done < <(env | awk -F= '/^GIT_/ { print $1 }')
root=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp -a "$root/." "$tmp/p"
cd "$tmp/p"
git add -A   # the copy as it would be committed
cp "$root/scripts/template-fill.sh" "$tmp/template-fill.sh"
PROJEKT=demo-app OWNER=Example OWNER_LC=example DOCKERHUB_NS=example JAHR=2026 SPDX=MIT IMAGE=$image \
  bash "$tmp/template-fill.sh" code "$forge" "$tmp/p"

for f in scripts/template-fill.sh scripts/template-check.sh .github/workflows/template.yml \
  .forgejo/workflows/template.yml; do
  [ ! -e "$f" ] || die "template-only file $f is still there"
done
[ -z "$(git ls-files -- '*.forgejo.md')" ] || die "*.forgejo.md left"
if [ "$mode" = local ]; then
  [ ! -e .github/workflows ] || die ".github/workflows exists"
  for f in ci nightly size release-local; do [ -f ".forgejo/workflows/$f.yml" ] || die ".forgejo/workflows/$f.yml missing"; done
  for f in release dockerhub-describe; do [ ! -e ".forgejo/workflows/$f.yml" ] || die "$f.yml must go with --local"; done
  if grep -rn 'permissions:' .forgejo/workflows; then die "permissions: under .forgejo/workflows"; fi
  [ "$(yq '.jobs.ci.uses' .forgejo/workflows/release-local.yml)" = ./.forgejo/workflows/ci.yml ] ||
    die "release-local.yml does not call ./.forgejo/workflows/ci.yml"
  grep -q 'dockerreg.services.shgnet:11001/example/demo-app' deploy/bastelpi/compose.yml || die "BastelPi image not set"
else
  [ ! -e .forgejo/workflows ] || die ".forgejo/workflows exists with --github"
  for f in ci nightly size release release-local dockerhub-describe; do
    [ -f ".github/workflows/$f.yml" ] || die ".github/workflows/$f.yml missing"
  done
  grep -q 'docker.io/example/demo-app' deploy/bastelpi/compose.yml || die "BastelPi image not set"
fi
[ "$(cat .forge)" = "$forge" ] || die ".forge is not $forge"

echo "== make lint test acceptance ($mode)"
make lint test acceptance
echo "== scripts/dockerhub-describe-test.sh ($mode)"
scripts/dockerhub-describe-test.sh
echo "template check $mode: ok"
