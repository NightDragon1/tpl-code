#!/usr/bin/env bash
# SPDX-FileCopyrightText: __JAHR__ __OWNER__
# SPDX-License-Identifier: __SPDX__
#
# Sets the short description and overview on Docker Hub. Needs HUB
# (docker.io/<namespace>/<name>), GITHUB_REPOSITORY, DOCKERHUB_USERNAME and
# DOCKERHUB_DESCRIBE_TOKEN, a Docker Hub token with Read, Write, Delete (Read &
# Write may push but not change the description: HTTP 403). Without
# DOCKERHUB_DESCRIBE_TOKEN the texts are checked and Docker Hub is skipped with
# a warning, exit 0. The overview is deploy/dockerhub/overview.md: each marker
# line is replaced by its part of README.md (security note: the paragraph
# starting with "Run it only"; the sections "## Quick start" and
# "## Important variables"), {version} is replaced, and {series} by the moving
# tag X.Y.x of a final version from 1.0 on (0.x and RC: the version). The forge is SERVER_URL
# (default https://github.com). GitHub: relative links in these parts become
# absolute: links on blob/v<VERSION>, because main already describes what is not
# released yet; CHANGELOG* and LICENSE* stay on blob/main, images on
# raw.githubusercontent.com/.../main. Absolute links to docs/ in overview.md have to
# be written as blob/v{version}/docs/...
# Any other server is a local Forgejo that Docker Hub readers cannot reach:
# relative images are dropped, relative links become plain text, and the
# overview must name no internal host (the Forgejo host, *.shgnet, *.lan,
# *.local, *.internal, *.home.arpa), no local registry (dockerreg.), no
# github.com/ and no ghcr.io. The short description is the first line of the
# overview that is not empty, a heading, a badge or image, HTML or a quote.
# An unfilled template placeholder <...> (anything in angle brackets that is no
# HTML tag, comment or <https://...> link) stops the script with exit 1 and its
# place in deploy/dockerhub/overview.md or README.md; this check comes last, so
# a stop for placeholders means all other checks passed.
# --dry-run prints both texts and does not call Docker Hub. Login and bearer
# token go through stdin and private files only, never through arguments or
# the log. All texts are checked before Docker Hub is called.
set -euo pipefail
cd "$(dirname "$0")/.."
dry=false
if [ "${1:-}" = --dry-run ]; then dry=true; shift; fi
[ $# -eq 1 ] || { echo "usage: dockerhub-describe.sh [--dry-run] VERSION" >&2; exit 2; }
version=$1
[[ "$version" =~ ^[0-9]+\.[0-9]+(\.[1-9][0-9]*|-rc[0-9]+)?$ ]] || { echo "::error::invalid version: $version"; exit 2; }
: "${GITHUB_REPOSITORY:?GITHUB_REPOSITORY is not set}"
$dry || : "${HUB:?HUB is not set}"

server=${SERVER_URL:-https://github.com}
server=${server%/}
forgejo=true
if [ "$server" = https://github.com ]; then forgejo=false; fi
raw="https://raw.githubusercontent.com/${GITHUB_REPOSITORY}/main"
blob="https://github.com/${GITHUB_REPOSITORY}/blob"
series=$version
if [[ "$version" =~ ^([1-9][0-9]*\.[0-9]+)(\.[0-9]+)?$ ]]; then series=${BASH_REMATCH[1]}.x; fi

section()  { awk -v h="## $1" '/^## / { on = ($0 == h) } on' README.md; }
security() { awk '/^Run it only/ { on = 1 } on && /^$/ { exit } on' README.md; }
absolute() {
  if $forgejo; then
    sed -e 's#!\[[^]]*](\([^):]*\))##g' -e 's#\[\([^]]*\)](\([^):]*\))#\1#g'
    return
  fi
  sed -e "s#!\[\([^]]*\)](\([^):]*\))#![\1]($raw/\2)#g" \
    -e "s#](\(\(CHANGELOG\|LICENSE\)[^):/]*\))#]($blob/main/\1)#g" \
    -e "s#](\([^):]*\))#]($blob/v$version/\1)#g"
}
part() {
  local text
  if [ "$1" = security ]; then text=$(security); else text=$(section "$1"); fi
  [ -n "$text" ] || { echo "::error::marker not filled: README.md has no part '$1'" >&2; return 1; }
  printf '%s\n' "$text" | absolute
}

full=$(while IFS= read -r line || [ -n "$line" ]; do
  case $line in
    "<!-- security note of README.md -->")       part security || exit 1 ;;
    "<!-- quick start of README.md -->")         part "Quick start" || exit 1 ;;
    "<!-- important variables of README.md -->") part "Important variables" || exit 1 ;;
    *) line=${line//\{series\}/$series}; printf '%s\n' "${line//\{version\}/$version}" ;;
  esac
done < deploy/dockerhub/overview.md) || exit 1

[ -n "$full" ] || { echo "::error::empty overview"; exit 1; }
if $forgejo; then
  host=${server#*://}; host=${host%%[:/]*}
  internal=$(printf '%s\n' "$full" | grep -nE -e "${host//./\\.}" -e 'dockerreg\.|github\.com/|ghcr\.io' \
    -e '[A-Za-z0-9-]\.(shgnet|lan|local|internal|home\.arpa)([^A-Za-z0-9.-]|$)' || true)
  [ -z "$internal" ] || { echo "::error::internal name in the overview: $(head -n 1 <<<"$internal")"; exit 1; }
fi
case $full in *"<!-- "*" of README.md -->"*) echo "::error::marker not filled"; exit 1 ;; esac
relative=$(printf '%s\n' "$full" | grep -oE '\]\([^)]*\)' | grep -v '^](https://' || true)
[ -z "$relative" ] || { echo "::error::relative link in the overview: $(head -n 1 <<<"$relative")"; exit 1; }
[ "$(printf '%s' "$full" | wc -m)" -le 25000 ] || { echo "::error::overview over 25000 characters"; exit 1; }
short=$(printf '%s\n' "$full" | grep -vE '^(#|\[!|!\[|<|>|[[:space:]]*$)' | head -n 1 || true)
[ -n "$short" ] || { echo "::error::no short description in the overview"; exit 1; }
[ "$(printf '%s' "$short" | wc -m)" -le 100 ] || { echo "::error::short description over 100 characters"; exit 1; }
html='a|abbr|b|blockquote|br|code|dd|del|details|div|dl|dt|em|h[1-6]|hr|i|img|ins|kbd|li|ol|p|picture|pre|q|s|samp|source|span|strong|sub|summary|sup|table|tbody|td|th|thead|tr|u|ul|var|video'
placeholder=$(printf '%s\n' "$full" | awk -v html="^/?($html)([[:space:]/].*)?$" '
  { s = $0
    while (match(s, /<[^<>[:space:]][^<>]*>/)) {
      t = substr(s, RSTART + 1, RLENGTH - 2)
      if (t !~ /^!--/ && t !~ /^https?:\/\// && tolower(t) !~ html) { print "<" t ">"; exit }
      s = substr(s, RSTART + RLENGTH)
    }
  }')
if [ -n "$placeholder" ]; then
  where=$(grep -nF -- "$placeholder" deploy/dockerhub/overview.md README.md 2>/dev/null | head -n 1 | cut -d: -f1,2 || true)
  echo "::error::unfilled placeholder $placeholder in the overview (${where:-place not found})"
  exit 1
fi
if $dry; then printf '%s\n\n%s\n' "$short" "$full"; exit 0; fi
: "${DOCKERHUB_USERNAME:?DOCKERHUB_USERNAME is not set}"
if [ -z "${DOCKERHUB_DESCRIBE_TOKEN:-}" ]; then
  echo "::warning::DOCKERHUB_DESCRIBE_TOKEN is not set (Docker Hub token with Read, Write, Delete); description of ${HUB#docker.io/} skipped, texts checked"
  exit 0
fi

repo=${HUB#docker.io/}
umask 077
login=$(mktemp); auth=$(mktemp)
trap 'rm -f "$login" "$auth"' EXIT
code=$(jq -n '{identifier: env.DOCKERHUB_USERNAME, secret: env.DOCKERHUB_DESCRIBE_TOKEN}' |
  curl -sS -o "$login" -w '%{http_code}' --data @- -H 'Content-Type: application/json' \
    https://hub.docker.com/v2/auth/token) || code=000
[ "$code" = 200 ] || { echo "::error::Docker Hub login failed (HTTP $code)"; exit 1; }
jq -er '"Authorization: Bearer " + .access_token' "$login" > "$auth"
code=$(jq -n --arg s "$short" --arg f "$full" '{description: $s, full_description: $f}' |
  curl -sS -o /dev/null -w '%{http_code}' -X PATCH --data @- -H 'Content-Type: application/json' \
    -H @"$auth" "https://hub.docker.com/v2/repositories/$repo/") || code=000
case $code in
  2??) echo "description of $repo set" ;;
  403) echo "::error::HTTP 403: DOCKERHUB_DESCRIBE_TOKEN needs Read, Write, Delete"; exit 1 ;;
  *) echo "::error::HTTP $code"; exit 1 ;;
esac
