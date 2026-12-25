#!/usr/bin/env bash
# SPDX-FileCopyrightText: __JAHR__ __OWNER__
# SPDX-License-Identifier: __SPDX__
#
# Are the two maintained releases still usable? The newest final release and the newest
# one of the series before, by the v* tags of the work tree (fetch-depth: 0):
#   with an image     every published image is readable and its signature is valid, the
#                     moving tags are right (scripts/image-tags.sh), the image starts
#                     (make smoke of the release)
#   without an image  archive, checksums and signature of the release are valid
# Changes nothing outside of this machine. Weekly job; needs cosign and docker.
# Environment: GITHUB_SERVER_URL, GITHUB_REPOSITORY; HUB_ON=true: a project on Forgejo
# publishes on Docker Hub too.
set -euo pipefail
image="__IMAGE__"
hub="docker.io/__DOCKERHUB_NS__/__PROJEKT__"
test_name=__PROJEKT__:test # the name make smoke starts
: "${GITHUB_SERVER_URL:?}" "${GITHUB_REPOSITORY:?}"
bad=0
fail() { echo "::error::$*"; bad=1; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"; git worktree prune' EXIT

finals=$(git tag -l 'v*' | grep -E '^v[0-9]+\.[0-9]+(\.[1-9][0-9]*)?$' | sort -V || true)
[ -n "$finals" ] || { echo "no final release yet, nothing to check"; exit 0; }
maintained=$(awk -F. '{ top[$1 "." $2] = $0 } !seen[$1 "." $2]++ { order[++n] = $1 "." $2 }
  END { for (i = n; i > 0 && i > n - 2; i--) print top[order[i]] }' <<<"$finals")

signed() { # image reference
  if [ "$GITHUB_SERVER_URL" = https://github.com ]; then
    cosign verify "$1" --certificate-oidc-issuer https://token.actions.githubusercontent.com \
      --certificate-identity-regexp "^https://github\\.com/${GITHUB_REPOSITORY//./\\.}/\\.github/workflows/release\\.yml@refs/tags/"
  elif [[ $1 == docker.io/* ]]; then cosign verify --key cosign.pub "$1"
  else cosign verify --key cosign.pub --rekor-threshold=0 "$1"; fi >/dev/null 2>"$tmp/err"
}
starts() { # tag image
  docker pull -q "$2" >/dev/null || { fail "$2 cannot be pulled"; return 0; }
  docker tag "$2" "$test_name"
  git worktree add -q --detach "$tmp/$1" "$1"
  (cd "$tmp/$1" && make smoke) || fail "$2 does not start (make smoke of $1)"
  git worktree remove --force "$tmp/$1"
}
files() { # tag: the release files of a project without an image
  local dir=$tmp/files-$1 name=${GITHUB_REPOSITORY#*/} f
  mkdir "$dir"
  for f in "$name-$1.tar.gz" SHA256SUMS SHA256SUMS.sigstore.json; do
    curl -fsSL --retry 2 -o "$dir/$f" "$GITHUB_SERVER_URL/$GITHUB_REPOSITORY/releases/download/$1/$f" ||
      { fail "release $1: $f cannot be loaded"; return 0; }
  done
  cosign verify-blob --key cosign.pub --rekor-threshold=0 --bundle "$dir/SHA256SUMS.sigstore.json" "$dir/SHA256SUMS" \
    >/dev/null 2>"$tmp/err" || { fail "release $1: the signature is not valid: $(head -c 200 "$tmp/err" | tr '\n' ' ')"; return 0; }
  (cd "$dir" && sha256sum --strict --quiet -c SHA256SUMS) || { fail "release $1: a checksum is wrong"; return 0; }
  echo "ok: release $1, archive and signature"
}

if [ "$(cat .image 2>/dev/null)" = none ]; then
  for tag in $maintained; do files "$tag"; done
  exit "$bad"
fi
if [ "$GITHUB_SERVER_URL" = https://github.com ]; then repos=("ghcr.io/${GITHUB_REPOSITORY,,}" "${hub,,}")
else
  repos=("$image")
  if [ "${HUB_ON:-}" = true ]; then repos+=("${hub,,}"); fi
fi
for tag in $maintained; do
  for repo in "${repos[@]}"; do
    if signed "$repo:${tag#v}"; then echo "ok: $repo:${tag#v} is signed"
    else fail "$repo:${tag#v}: no valid signature: $(head -c 200 "$tmp/err" | tr '\n' ' ')"; fi
  done
  starts "$tag" "${repos[0]}:${tag#v}"
done
bash scripts/image-tags.sh "${repos[@]}" || bad=1
exit "$bad"
