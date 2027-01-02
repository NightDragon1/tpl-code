#!/usr/bin/env bash
# SPDX-FileCopyrightText: __JAHR__ __OWNER__
# SPDX-License-Identifier: __SPDX__
#
# Tests dockerhub-describe.sh --dry-run against an example README and
# overview in a temporary directory, then against the files of this
# repository: the GitHub variant and the Forgejo variant: the Forgejo overview
# must name neither services.shgnet nor github.com/ nor ghcr.io. The template
# keeps the Forgejo variant in *.forgejo.md; a project made with --local has it
# in the plain files (.forge = forgejo), one made with --github has none.
# The files of this repository may still hold template placeholders <...>:
# then the script must stop for exactly that reason (all other checks passed).
# Never calls Docker Hub.
# Backticks in patterns are literal Markdown.
# shellcheck disable=SC2016
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export GITHUB_REPOSITORY=example/demo
unset HUB DOCKERHUB_USERNAME DOCKERHUB_TOKEN DOCKERHUB_DESCRIBE_TOKEN SERVER_URL
fails=0

readme() {
  cat <<'EOF'
# Demo

Intro.

Run it only in a LAN. TLS comes from a
[reverse proxy](docs/proxy.md).

This paragraph is not part of the security note.

## Quick start

See [compose](deploy/compose/) and [site](https://example.org).

Changes: [CHANGELOG](CHANGELOG.md#14), [license](LICENSE), [old changes](docs/CHANGELOG.md).

![Diagram](assets/arch.svg) [![Badge](assets/badge.svg)](docs/badge.md)

```sh
docker run demo:1.4
```

## First steps

Not copied.

## Important variables

| Variable | Default | Purpose |
|---|---|---|
| `DEMO_PORT` | `8080` | Port |

## Links
EOF
}

overview() {
  cat <<'EOF'
# Demo panel

[![CI](https://example.org/badge.svg)](https://example.org/ci)

Demo panel – does demo things.
More text.

<!-- security note of README.md -->

Tags: `1.x`, `{series}` and `{version}`.

<!-- quick start of README.md -->

<!-- important variables of README.md -->
EOF
}

# setup README OVERVIEW: writes an example repository to $tmp/repo.
setup() {
  rm -rf "$tmp/repo"
  mkdir -p "$tmp/repo/scripts" "$tmp/repo/deploy/dockerhub"
  cp "$here/dockerhub-describe.sh" "$tmp/repo/scripts/"
  printf '%s\n' "$1" > "$tmp/repo/README.md"
  printf '%s\n' "$2" > "$tmp/repo/deploy/dockerhub/overview.md"
}

# expect NAME RC PATTERN: runs the script, checks exit code and output.
expect() {
  local out rc=0
  out=$("$tmp/repo/scripts/dockerhub-describe.sh" --dry-run 1.4 2>&1) || rc=$?
  if [ "$rc" != "$2" ] || ! grep -qF -- "$3" <<<"$out"; then
    echo "FAIL $1: exit $rc, want $2 and '$3'"; printf '%s\n' "$out" | sed 's/^/  /'
    fails=$((fails + 1))
  else
    echo "ok   $1"
  fi
}

# refute NAME PATTERN: output of the last good example must not contain PATTERN.
refute() {
  if grep -qF -- "$2" < <("$tmp/repo/scripts/dockerhub-describe.sh" --dry-run 1.4); then
    echo "FAIL $1: output contains '$2'"; fails=$((fails + 1))
  else
    echo "ok   $1"
  fi
}

setup "$(readme)" "$(overview)"
expect short-description 0 $'Demo panel – does demo things.\n\n# Demo panel'
expect security-note 0 $'Run it only in a LAN. TLS comes from a\n[reverse proxy](https://github.com/example/demo/blob/v1.4/docs/proxy.md).'
expect quick-start 0 '## Quick start'
expect relative-link-absolute 0 '[compose](https://github.com/example/demo/blob/v1.4/deploy/compose/)'
expect image-raw 0 '![Diagram](https://raw.githubusercontent.com/example/demo/main/assets/arch.svg)'
expect linked-image 0 '[![Badge](https://raw.githubusercontent.com/example/demo/main/assets/badge.svg)](https://github.com/example/demo/blob/v1.4/docs/badge.md)'
expect changelog-on-main 0 '[CHANGELOG](https://github.com/example/demo/blob/main/CHANGELOG.md#14)'
expect license-on-main 0 '[license](https://github.com/example/demo/blob/main/LICENSE)'
expect changelog-in-docs-on-tag 0 '[old changes](https://github.com/example/demo/blob/v1.4/docs/CHANGELOG.md)'
expect absolute-link-kept 0 '[site](https://example.org)'
expect variables 0 '| `DEMO_PORT` | `8080` | Port |'
expect version 0 'Tags: `1.x`, `1.4.x` and `1.4`.'
refute security-note-one-paragraph 'not part of the security note'
refute section-ends-at-next-heading 'Not copied.'
refute markers-replaced 'of README.md -->'

# Forgejo mode: relative links become text, relative images go, nothing internal.
export SERVER_URL=https://git.example:3000/
expect forgejo-link-text 0 'See compose and [site](https://example.org).'
refute forgejo-no-image 'assets/'
refute forgejo-no-server 'git.example'
refute forgejo-no-github 'github'
setup "$(readme | sed 's#^See .*#Docs on [wiki](https://wiki.services.shgnet/demo).#')" "$(overview)"
expect forgejo-internal-host 1 'internal name in the overview'
setup "$(readme | sed 's#^See .*#Also on [Forgejo](https://git.example:3000/example/demo).#')" "$(overview)"
expect forgejo-server-host 1 'internal name in the overview'
setup "$(readme | sed 's#^docker run demo:1.4#docker run dockerreg.example:11001/demo:1.4#')" "$(overview)"
expect forgejo-local-registry 1 'internal name in the overview'
unset SERVER_URL

setup "$(readme | sed 's/^## Quick start$/## Quickstart/')" "$(overview)"
expect missing-section 1 "README.md has no part 'Quick start'"

setup "$(readme | sed 's/^Run it only/Run only/')" "$(overview)"
expect missing-security-note 1 "README.md has no part 'security'"

setup "$(readme)" "$(overview; echo '<!-- quick  start of README.md -->')"
expect unknown-marker 1 'marker not filled'

setup "$(readme)" "$(overview; echo 'See [notes](notes.md).')"
expect relative-link-in-overview 1 'relative link in the overview: ](notes.md)'

setup "$(readme)" "$(overview | sed "s/^Demo panel – .*/$(printf 'x%.0s' {1..101})/")"
expect long-short-description 1 'short description over 100 characters'

setup "$(readme)" "$(overview; head -c 25001 /dev/zero | tr '\0' x)"
expect long-overview 1 'overview over 25000 characters'

setup "$(readme)" "$(overview; echo 'Listens on <port>.')"
expect placeholder-in-overview 1 'unfilled placeholder <port> in the overview (deploy/dockerhub/overview.md:'
setup "$(readme | sed 's#^docker run demo:1.4#docker run -p <port>:8080 demo:1.4#')" "$(overview)"
expect placeholder-in-readme 1 'unfilled placeholder <port> in the overview (README.md:'
setup "$(readme)" "$(overview; echo '<p align="center"><img src="https://example.org/a.png" alt="A"><br/></p>'
  echo 'See <https://example.org> and <!-- a comment -->.')"
expect html-is-no-placeholder 0 '<p align="center">'

# Without DOCKERHUB_DESCRIBE_TOKEN: texts checked, Docker Hub skipped, exit 0.
setup "$(readme)" "$(overview)"
rc=0
out=$(HUB=docker.io/example/demo DOCKERHUB_USERNAME=example "$tmp/repo/scripts/dockerhub-describe.sh" 1.4 2>&1) || rc=$?
if [ "$rc" = 0 ] && grep -qF 'DOCKERHUB_DESCRIBE_TOKEN is not set' <<<"$out"; then
  echo "ok   no-describe-token-skips"
else
  echo "FAIL no-describe-token-skips: exit $rc"; printf '%s\n' "$out" | sed 's/^/  /'; fails=$((fails + 1))
fi

setup "$(readme)" "$(overview)"
rc=0; "$tmp/repo/scripts/dockerhub-describe.sh" --dry-run latest >/dev/null 2>&1 || rc=$?
if [ "$rc" = 2 ]; then echo "ok   invalid-version"; else echo "FAIL invalid-version: exit $rc"; fails=$((fails + 1)); fi

# Versions: X.Y, X.Y-rcN and X.Y.Z (Z >= 1); {series} is X.Y.x from 1.0 on.
for case in '1.4 0 1.4.x' '1.4.1 0 1.4.x' '1.4-rc1 0 1.4-rc1' '0.9 0 0.9' '1.4.0 2 -' '1.4.1-rc1 2 -' '1.4.1.1 2 -'; do
  read -r v want series <<<"$case"
  rc=0; out=$("$tmp/repo/scripts/dockerhub-describe.sh" --dry-run "$v" 2>&1) || rc=$?
  if [ "$rc" = "$want" ] && { [ "$series" = - ] || grep -qF "Tags: \`1.x\`, \`$series\` and \`$v\`." <<<"$out"; }; then
    echo "ok   version-$v"
  else
    echo "FAIL version-$v: exit $rc, want $want"; fails=$((fails + 1))
  fi
done

# The links of a maintenance release go to its own tag.
out=$("$tmp/repo/scripts/dockerhub-describe.sh" --dry-run 1.4.1)
if grep -qF '[compose](https://github.com/example/demo/blob/v1.4.1/deploy/compose/)' <<<"$out" &&
  grep -qF '[license](https://github.com/example/demo/blob/main/LICENSE)' <<<"$out"; then
  echo "ok   links-of-1.4.1"
else
  echo "FAIL links-of-1.4.1"; printf '%s\n' "$out" | sed 's/^/  /'; fails=$((fails + 1))
fi

# own NAME: dry run of the files in $tmp/repo or of this repository (no args);
# exit 0, or exit 1 only for unfilled template placeholders, passes.
own() {
  local out rc=0 script="$tmp/repo/scripts/dockerhub-describe.sh"
  if [ "$1" = this-repository ]; then script="$here/dockerhub-describe.sh"; fi
  out=$("$script" --dry-run 1.0 2>&1) || rc=$?
  if [ "$rc" = 0 ]; then
    echo "ok   $1"
  elif [ "$rc" = 1 ] && [ "$(grep -c '::error::' <<<"$out")" = 1 ] && grep -q '::error::unfilled placeholder' <<<"$out"; then
    echo "ok   $1 (template placeholders still open: $(grep -o '<[^>]*> in the overview ([^)]*)' <<<"$out"))"
  else
    echo "FAIL $1: exit $rc"; printf '%s\n' "$out" | sed 's/^/  /'; fails=$((fails + 1))
  fi
  OWN_OUT=$out
}
own this-repository

# Forgejo variant of this repository: *.forgejo.md in the template, the plain
# files in a project made with repotools/new-project.sh (NightDragon/scripts)
# --local, none with --github.
root="$here/.."
if [ -f "$root/README.forgejo.md" ]; then fv=.forgejo
elif [ "$(cat "$root/.forge" 2>/dev/null)" = forgejo ]; then fv=
else fv=none
fi
if [ "$fv" != none ]; then
  setup "$(cat "$root/README$fv.md")" "$(cat "$root/deploy/dockerhub/overview$fv.md")"
  export SERVER_URL=https://git.services.shgnet:11110
  own this-repository-forgejo
  if grep -nE 'services\.shgnet|github\.com/|ghcr\.io' <<<"$OWN_OUT"; then
    echo "FAIL forgejo-overview-without-internal-names"; fails=$((fails + 1))
  elif grep -q '::error::unfilled placeholder' <<<"$OWN_OUT"; then
    # The placeholder check is the last one: the script has checked the names.
    echo "ok   forgejo-overview-without-internal-names (checked by the script before the placeholders)"
  else
    echo "ok   forgejo-overview-without-internal-names"
  fi
  if grep -nE 'github\.com/|ghcr\.io' "$root/README$fv.md" "$root/SECURITY$fv.md" \
    "$root/deploy/dockerhub/overview$fv.md"; then
    echo "FAIL forgejo-variant-without-github"; fails=$((fails + 1))
  else
    echo "ok   forgejo-variant-without-github"
  fi
  unset SERVER_URL
fi

[ "$fails" = 0 ] || { echo "$fails failed"; exit 1; }
