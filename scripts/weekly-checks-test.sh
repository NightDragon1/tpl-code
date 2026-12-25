#!/usr/bin/env bash
# SPDX-FileCopyrightText: __JAHR__ __OWNER__
# SPDX-License-Identifier: __SPDX__
#
# Tests release-check.sh and access-check.sh with fake docker, cosign, curl and make.
# Never calls a server.
set -euo pipefail
while IFS= read -r v; do unset "$v"; done < <(env | awk -F= '/^GIT_/ { print $1 }')
dir=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export FAKE=$tmp/fake GITHUB_REPOSITORY=Example/demo GITHUB_SERVER_URL=https://github.com
mkdir -p "$tmp/bin" "$tmp/repo/scripts" "$FAKE"
# $FAKE/bad: a word in the arguments that makes the call fail.
cat >"$tmp/bin/tool" <<'SH'
#!/usr/bin/env bash
echo "${0##*/} $*" >>"$FAKE/calls"
[ "$1" != login ] || { read -r pw; [ "$pw" != expired ]; exit; }
[ ! -s "$FAKE/bad" ] || ! grep -qF -- "$(cat "$FAKE/bad")" <<<"${0##*/} $*" || { echo "it is bad" >&2; exit 1; }
if [ "${0##*/}" = curl ]; then
  while [ $# -gt 0 ]; do case $1 in -o) out=$2; shift ;; esac; shift; done
  case $out in *SHA256SUMS) sum=$(echo data | sha256sum); echo "${sum%% *}  demo-$(basename "$(dirname "$out")" | sed 's/^files-//').tar.gz" >"$out" ;; *) echo data >"$out" ;; esac
fi
SH
chmod +x "$tmp/bin/tool"
for t in docker cosign curl make; do ln -s tool "$tmp/bin/$t"; done
export PATH=$tmp/bin:$PATH
sed -e 's|^image=.*|image=registry.example/example/demo|; s|^hub=.*|hub=docker.io/Example/demo|; s|^test_name=.*|test_name=demo:test|' "$dir/release-check.sh" >"$tmp/repo/scripts/release-check.sh"
# shellcheck disable=SC2016 # for the fake script
printf '#!/bin/sh\necho "image-tags $*" >>"$FAKE/calls"\n' >"$tmp/repo/scripts/image-tags.sh"
chmod +x "$tmp/repo/scripts/"*
cd "$tmp/repo"
git init -q .
git add -A
git -c user.name=test -c user.email=test@example.org -c commit.gpgsign=false commit -qm test
fails=0
run() { : >"$FAKE/calls"; echo "${1:-}" >"$FAKE/bad"; [ -n "${1:-}" ] || : >"$FAKE/bad"; rc=0; out=$(scripts/release-check.sh 2>&1) || rc=$?; }
check() { # NAME EXIT [TEXT in output or calls]
  if [ "$rc" = "$2" ] && { [ -z "${3:-}" ] || grep -qF -- "$3" <<<"$out" || grep -qF -- "$3" "$FAKE/calls"; }; then echo "ok   $1"
  else echo "FAIL $1: exit $rc"; printf '  %s\n' "$out"; sed 's/^/  call: /' "$FAKE/calls"; fails=$((fails + 1)); fi
}
never() { if grep -qF -- "$2" "$FAKE/calls"; then echo "FAIL $1"; sed 's/^/  call: /' "$FAKE/calls"; fails=$((fails + 1)); else echo "ok   $1"; fi; }

run; check no-release-yet 0 'nothing to check'
for t in v0.9 v1.3 v1.4 v1.4.1 v1.5 v1.5.1 v1.6-rc1; do git -c tag.gpgsign=false -c tag.forceSignAnnotated=false tag "$t"; done
run; check github-all-right 0 'cosign verify docker.io/example/demo:1.5.1 --certificate'
check github-ghcr 0 'cosign verify ghcr.io/example/demo:1.4.1 --certificate'
check starts-the-release 0 'docker tag ghcr.io/example/demo:1.4.1 demo:test'
check checks-the-tags 0 'image-tags ghcr.io/example/demo docker.io/example/demo'
never only-two-series demo:1.3
never no-older-patch 'demo:1.4 '
run 'cosign verify docker.io/example/demo:1.4.1'; check bad-signature 1 'docker.io/example/demo:1.4.1: no valid signature: it is bad'
run 'make smoke'; check does-not-start 1 'does not start (make smoke of v1.5.1)'
run 'docker pull'; check not-there 1 'cannot be pulled'
export GITHUB_SERVER_URL=https://forge.example
run; check forgejo-local-registry 0 'cosign verify --key cosign.pub --rekor-threshold=0 registry.example/example/demo:1.5.1'
never forgejo-no-hub docker.io
HUB_ON=true run; check forgejo-hub 0 'cosign verify --key cosign.pub docker.io/example/demo:1.5.1'
echo none >.image
run; check files-all-right 0 'ok: release v1.4.1, archive and signature'
run 'cosign verify-blob'; check files-bad-signature 1 'release v1.5.1: the signature is not valid'
run v1.4.1/SHA256SUMS; check files-missing 1 'release v1.4.1: SHA256SUMS cannot be loaded'

access() { : >"$FAKE/bad"; : >"$FAKE/calls"; rc=0; out=$(env "$@" bash "$dir/access-check.sh" 2>&1) || rc=$?; }
access DOCKERHUB_PULL_USERNAME=u DOCKERHUB_PULL_TOKEN=good; check login-works 0 'ok: DOCKERHUB_PULL_TOKEN'
check login-not-set 0 'not set here: DOCKERHUB_TOKEN'
never login-not-in-the-arguments good
access DOCKERHUB_USERNAME=u DOCKERHUB_TOKEN=good DOCKERHUB_DESCRIBE_TOKEN=expired
check login-expired 1 '::error::DOCKERHUB_DESCRIBE_TOKEN: sign-in to docker.io fails'
access REGISTRY=registry.example REGISTRY_USER=u REGISTRY_PASSWORD=expired
check registry-expired 1 'REGISTRY_PASSWORD: sign-in to registry.example fails'
[ "$fails" = 0 ] || { echo "$fails failed"; exit 1; }
