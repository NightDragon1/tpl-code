#!/usr/bin/env bash
# SPDX-FileCopyrightText: __JAHR__ __OWNER__
# SPDX-License-Identifier: __SPDX__
#
# Template only; removed from every project it makes. Simulates
# repotools/new-project.sh (NightDragon/scripts, see repotools/README.md) --local, --local --no-image or --github on a copy of this
# repository with test values (scripts/template-fill.sh, the same script
# new-project.sh runs), then checks the layout of the mode, runs actionlint on
# the resulting workflows (lint, test, acceptance and full of ci.yml run on
# documentation too, a red test commit runs only its own test), and make lint test acceptance, scripts/release-version-test.sh,
# scripts/maintenance-check-test.sh, make docs-current and (with an image)
# scripts/dockerhub-describe-test.sh, without an image shellcheck on every *.sh
# (as the lint job of ci.yml) in it. First it tests the permissions removal and
# the image markers of the fill script on fixtures.
#   scripts/template-check.sh local|local-no-image|github
# Needs actionlint; local-no-image also shellcheck. Never pushes; the copy is deleted.
set -euo pipefail
die() { echo "FAIL: $*" >&2; exit 1; }
[ $# -eq 1 ] || die "usage: template-check.sh local|local-no-image|github"
mode=$1
fill_opts=()
case $mode in
  local) forge=forgejo; image=dockerreg.services.shgnet:11001/example/demo-app ;;
  local-no-image) forge=forgejo; image=none; fill_opts=(--no-image) ;;   # as new-project.sh
  github) forge=github; image=docker.io/example/demo-app ;;
  *) die "mode must be local, local-no-image or github" ;;
esac
# No git setting of the caller reaches the copy.
while IFS= read -r v; do unset "$v"; done < <(env | awk -F= '/^GIT_/ { print $1 }')
unset MAINTENANCE AUDIT AUDIT_NA SHIPPED SHIPPED_LOCK SHIPPED_NA
root=$(cd "$(dirname "$0")/.." && pwd)
command -v actionlint >/dev/null || die "actionlint is missing"
if [ "$mode" = local-no-image ]; then command -v shellcheck >/dev/null || die "shellcheck is missing"; fi
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

echo "== permissions removal (fixture)"
# shellcheck source=/dev/null # only the function drop_permissions
source <(sed -n '/^drop_permissions() {/,/^}/p' "$root/scripts/template-fill.sh")
declare -F drop_permissions >/dev/null || die "drop_permissions not found in scripts/template-fill.sh"
cat >"$tmp/in.yml" <<'YAML'
on:
  push:
permissions:
  contents: read

  # comment inside the block
  packages: write
concurrency: x
jobs:
  a:
    runs-on: u
    permissions: read-all
    steps:
      - run: echo
        # deep comment, not in a block

  b:
    permissions: {}
    runs-on: u
  c:
    permissions:
      id-token: write
      # deep comment at the end of the block

    # job comment
    runs-on: u

  d:
    runs-on: u
    permissions:
      contents: read
YAML
cat >"$tmp/want.yml" <<'YAML'
on:
  push:
concurrency: x
jobs:
  a:
    runs-on: u
    steps:
      - run: echo
        # deep comment, not in a block

  b:
    runs-on: u
  c:

    # job comment
    runs-on: u

  d:
    runs-on: u
YAML
drop_permissions "$tmp/in.yml"
diff -u "$tmp/want.yml" "$tmp/in.yml" || die "drop_permissions: unexpected result (diff above)"

echo "== image markers (fixture)"
# shellcheck source=/dev/null # only the function drop_markers
source <(sed -n '/^drop_markers() {/,/^}/p' "$root/scripts/template-fill.sh")
declare -F drop_markers >/dev/null || die "drop_markers not found in scripts/template-fill.sh"
cat >"$tmp/m.txt" <<'TXT'
a
b   # image-only
c # no-image-only
# >>> image-only
d
# <<< image-only
<!-- >>> no-image-only -->
e
<!-- <<< no-image-only -->
f # image-only-not
TXT
for noimage in false true; do
  cp "$tmp/m.txt" "$tmp/m.$noimage"
  drop_markers "$tmp/m.$noimage"
done
[ "$(tr '\n' ' ' <"$tmp/m.false")" = 'a b d f # image-only-not ' ] || die "drop_markers with an image: $(cat "$tmp/m.false")"
[ "$(tr '\n' ' ' <"$tmp/m.true")" = 'a c e f # image-only-not ' ] || die "drop_markers without an image: $(cat "$tmp/m.true")"
echo "== maintenance-check.sh takes any fill value ($mode)"
# The placeholders stand in quotes: a value with blanks and brackets is no syntax error.
for value in "$image" 'none (.image = none)'; do
  sed -e "s|__IMAGE__|$value|g" -e "s|__DOCKERHUB_NS__|$value|g" "$root/scripts/maintenance-check.sh" >"$tmp/values.sh"
  bash -n "$tmp/values.sh" || die "maintenance-check.sh is no valid script with the value '$value'"
  # shellcheck disable=SC2016 # expanded by the inner bash
  out=$(env -i bash -euc 'source "$1"; echo "$hub_ns|$image"' _ <(grep -E '^(hub_ns|image)=' "$tmp/values.sh"))
  [ "$out" = "$value|$value" ] || die "maintenance-check.sh reads '$out', want '$value' twice"
done

cp -a "$root/." "$tmp/p"
cd "$tmp/p"
git add -A   # the copy as it would be committed
cp "$root/scripts/template-fill.sh" "$tmp/template-fill.sh"
PROJEKT=demo-app OWNER=Example OWNER_LC=example DOCKERHUB_NS=example JAHR=2026 SPDX=MIT IMAGE=$image \
  bash "$tmp/template-fill.sh" "${fill_opts[@]}" code "$forge" "$tmp/p"

grep -qxF "image=\"$image\"" scripts/maintenance-check.sh || die "maintenance-check.sh: image is not \"$image\""
for f in scripts/template-fill.sh scripts/template-check.sh .github/workflows/template.yml \
  .forgejo/workflows/template.yml; do
  [ ! -e "$f" ] || die "template-only file $f is still there"
done
# The changelog starts empty: head and "## Unreleased", no entry of the template.
[ "$(grep -c . CHANGELOG.md)" = 3 ] && [ "$(tail -n 1 CHANGELOG.md)" = '## Unreleased' ] ||
  die "CHANGELOG.md does not start empty: $(head -n 12 CHANGELOG.md)"
[ -z "$(git ls-files -- '*.forgejo.md' '*.noimage.md')" ] || die "*.forgejo.md or *.noimage.md left"
if [ "$mode" = local-no-image ]; then
  [ ! -e .github/workflows ] || die ".github/workflows exists"
  for f in ci nightly weekly size release-files; do [ -f ".forgejo/workflows/$f.yml" ] || die ".forgejo/workflows/$f.yml missing"; done
  for f in release dockerhub-describe release-local; do [ ! -e ".forgejo/workflows/$f.yml" ] || die "$f.yml must go with --no-image"; done
  for f in Dockerfile deploy/bastelpi deploy/dockerhub scripts/dockerhub-describe.sh scripts/dockerhub-describe-test.sh scripts/scan.sh scripts/image-tags.sh; do
    [ ! -e "$f" ] || die "$f must go with --no-image"
  done
  [ "$(cat .image)" = none ] || die ".image is not none"
  if grep -rn 'permissions:' .forgejo/workflows; then die "permissions: under .forgejo/workflows"; fi
  grep -qE '^    uses: \./\.forgejo/workflows/ci\.yml$' .forgejo/workflows/release-files.yml ||
    die "release-files.yml does not call ./.forgejo/workflows/ci.yml"
  grep -q 'shellcheck of every \*.sh' .forgejo/workflows/ci.yml || die "ci.yml: no shellcheck step in lint"
  if grep -q 'dockerhub-describe-test' .forgejo/workflows/ci.yml; then die "ci.yml still runs dockerhub-describe-test.sh"; fi
  if grep -qE '^ *- (image|image-all|sbom)$' .forgejo/workflows/ci.yml .forgejo/workflows/nightly.yml; then
    die "image targets left in the matrices of ci.yml or nightly.yml"
  fi
  grep -q '^## Gestreamte Skripte' CLAUDE.md || die "CLAUDE.md: no rules for streamed scripts"
  grep -q 'raw/tag/<tag>/<path> | bash' README.md || die "README.md: no curl call of a script"
  for f in ci nightly weekly size release-files; do
    [ "$(grep -c '^$' ".forgejo/workflows/$f.yml")" = "$(grep -c '^$' "$root/.github/workflows/$f.yml")" ] ||
      die "blank lines lost in .forgejo/workflows/$f.yml"
  done
  workflows=(.forgejo/workflows/*.yml)
else
  [ ! -e .image ] || die ".image exists with an image"
  if grep -q 'release-files\.yml$' < <(git ls-files); then die "release-files.yml must go with an image"; fi
  if grep -q 'Gestreamte Skripte' CLAUDE.md; then die "CLAUDE.md: rules for streamed scripts with an image"; fi
  if grep -q 'image-only' .github/workflows/*.yml .forgejo/workflows/*.yml 2>/dev/null; then die "image markers left"; fi
fi
if [ "$mode" = local-no-image ]; then
  : # checked above
elif [ "$mode" = local ]; then
  [ ! -e .github/workflows ] || die ".github/workflows exists"
  for f in ci nightly weekly size release-local; do [ -f ".forgejo/workflows/$f.yml" ] || die ".forgejo/workflows/$f.yml missing"; done
  for f in release dockerhub-describe; do [ ! -e ".forgejo/workflows/$f.yml" ] || die "$f.yml must go with --local"; done
  if grep -rn 'permissions:' .forgejo/workflows; then die "permissions: under .forgejo/workflows"; fi
  grep -qE '^    uses: \./\.forgejo/workflows/ci\.yml$' .forgejo/workflows/release-local.yml ||
    die "release-local.yml does not call ./.forgejo/workflows/ci.yml"
  grep -q 'dockerreg.services.shgnet:11001/example/demo-app' deploy/bastelpi/compose.yml || die "BastelPi image not set"
  # Only the permissions lines go: every blank line stays.
  for f in ci nightly weekly size release-local; do
    [ "$(grep -c '^$' ".forgejo/workflows/$f.yml")" = "$(grep -c '^$' "$root/.github/workflows/$f.yml")" ] ||
      die "blank lines lost in .forgejo/workflows/$f.yml"
  done
  workflows=(.forgejo/workflows/*.yml)
else
  [ ! -e .forgejo/workflows ] || die ".forgejo/workflows exists with --github"
  for f in ci nightly weekly size release release-local dockerhub-describe; do
    [ -f ".github/workflows/$f.yml" ] || die ".github/workflows/$f.yml missing"
  done
  grep -q 'docker.io/example/demo-app' deploy/bastelpi/compose.yml || die "BastelPi image not set"
  workflows=(.github/workflows/*.yml)
fi
[ "$(cat .forge)" = "$forge" ] || die ".forge is not $forge"
# Run names [<workflow>, <target>] - <content> stay in every generated workflow.
for f in "${workflows[@]}"; do
  grep -qE '^run-name: ' "$f" || die "$f has no run-name"
  cmp -s <(sed -n '/^run-name: /,/^on:$/p' "$f") \
    <(sed -n '/^run-name: /,/^on:$/p' "$root/.github/workflows/$(basename "$f")") ||
    die "run-name of $f differs from the template"
  # No '#' in a run name: Forgejo would link only the part after it.
  ! grep -q '#' < <(sed -n '/^run-name: /,/^on:$/p' "$f") || die "run-name of $f contains '#'"
done
for f in ci size template; do
  [ ! -f "$(dirname "${workflows[0]}")/$f.yml" ] ||
    grep -q "PR {0}\]" "$(dirname "${workflows[0]}")/$f.yml" || die "$f.yml run-name lacks 'PR <n>'"
done
grep -q "\[Nightly, Run {0}\]" "$(dirname "${workflows[0]}")/nightly.yml" || die "nightly.yml run-name lacks 'Run <n>'"

# Required jobs never skip on documentation: Forgejo counts a skipped required
# check as not passed. Job if without changes, first step the notice, every
# further step with the if on changes. Red test commit (Expected-Red): lint stops right
# after the checkout; every check in test and acceptance has an if on red_only.
ci=$(dirname "${workflows[0]}")/ci.yml
for job in lint test acceptance full; do
  awk -v job="$job" '
    /^  [a-z][a-z-]*:$/ { in_job = ($0 == "  " job ":"); next }
    !in_job { next }
    /^    if: / && /needs\.changes/ { print "job if uses changes"; bad = 1 }
    /^      - / { if (n > 0) check(); n++; has_if = 0; has_red = 0; has_run = 0 }
    /^      (  |- )if: needs\.changes\.outputs\.code == .true.( && .*)?$/ { has_if = 1 }
    /^      (  |- )if: .* && needs\.changes\.outputs\.red_commit == .true.$/ && n == 3 { lint_red = 1 }
    /the fix must follow/ && n == 3 { lint_text = 1 }
    /^      (  |- )if: .* && needs\.changes\.outputs\.red_only == .true.$/ { has_red = 1 }
    /^      (  |- )if: .* && needs\.changes\.outputs\.red_only != .true.$/ { has_red = 2 }
    /^        run:/ && n > 1 { has_run = 1 }
    index($0, "make " job "-red FILES=") && has_red == 1 { slim = 1 }
    /documentation only, nothing to check/ { if (n == 1) first_notice = 1 }
    function check() {
      if (n > 1 && !has_if) { print "step " n " has no if on changes"; bad = 1 }
      if (has_run && !has_red && (job == "test" || job == "acceptance")) { print "step " n " has no if on red_only"; bad = 1 }
    }
    END {
      if (n > 0) check()
      if (!first_notice) { print "first step is not the notice"; bad = 1 }
      if (job == "lint" && !(lint_red && lint_text)) { print "the step after the checkout does not stop a red test commit"; bad = 1 }
      if ((job == "test" || job == "acceptance") && !slim) { print "no step for a red test commit"; bad = 1 }
      exit bad
    }
  ' "$ci" || die "$ci: job $job breaks a rule for documentation or red test commits (see above)"
done

# Every tool pinned by checksum carries the comment Renovate reads (renovate.json).
for f in "${workflows[@]}"; do
  [ "$(grep -c ' SHA256: ' "$f")" = "$(grep -A1 '# renovate: datasource=github-release-attachments ' "$f" | grep -c ' VERSION: v')" ] ||
    die "$f: a pinned tool without its renovate comment"
done

echo "== actionlint ${workflows[*]}"
# Config by path: with --local there is no .github/workflows to find it from.
actionlint -config-file .github/actionlint.yaml "${workflows[@]}"

if [ "$mode" = local-no-image ]; then
  echo "== shellcheck of every *.sh ($mode, as the lint job)"
  git ls-files -z -- '*.sh' | xargs -0 -r shellcheck -x
fi
echo "== make lint test acceptance ($mode)"
make lint test acceptance
echo "== make docs-current ($mode)"
make docs-current
echo "== make targets: not configured, not applicable ($mode)"
targets=(build lint test test-all acceptance e2e audit shipped image smoke upgrade)
for t in "${targets[@]}"; do
  out=$(make -s "$t" 2>&1) || die "make $t: red without MAINTENANCE: $out"
  grep -q "::warning::$t: not configured" <<<"$out" || die "make $t: no warning: $out"
  if out=$(make -s "$t" MAINTENANCE=1 2>&1); then die "make $t passes a maintenance run: $out"; fi
  grep -q "::error::$t: not configured" <<<"$out" || die "make $t on maintenance: $out"
done
# shellcheck disable=SC2016 # make syntax
printf 'na: ; $(call NA,no data)\nempty: ; $(call NA,)\n' >"$tmp/na.mk"
out=$(make -s -f Makefile -f "$tmp/na.mk" na MAINTENANCE=1) && [ "$out" = 'na: not applicable: no data' ] ||
  die "not applicable: $out"
if make -s -f Makefile -f "$tmp/na.mk" empty >/dev/null 2>&1; then die "not applicable without a reason passes"; fi
out=$(make -s audit MAINTENANCE=1 AUDIT_NA='no dependencies') || die "audit, not applicable: $out"
out=$(make -s shipped MAINTENANCE=1 SHIPPED_NA='no bundler') || die "shipped, not applicable: $out"
out=$(CI=true make -s audit MAINTENANCE=1 AUDIT='echo CVE-1; false') || die "audit red on maintenance: $out"
! grep -q CVE-1 <<<"$out" || die "audit shows its list in the CI on maintenance: $out"
out=$(CI='' GITHUB_ACTIONS='' make -s audit MAINTENANCE=1 AUDIT='echo CVE-1; false') || die "audit, local, red: $out"
grep -q CVE-1 <<<"$out" || die "audit, local maintenance run shows no list: $out"
if make -s audit AUDIT=false >/dev/null 2>&1; then die "audit findings must stay red without MAINTENANCE"; fi
echo "== make test-red and acceptance-red ($mode)"
mkdir -p acceptance
for t in good bad; do
  printf 'echo "ran %s"; [ %s = good ]\n' "$t" "$t" | tee "scripts/$t-test.sh" >"acceptance/$t-test.sh"
done
for t in test:scripts acceptance:acceptance; do
  d=${t#*:} t=${t%:*}
  out=$(make -s "$t-red" FILES="$d/good-test.sh" 2>&1) || die "make $t-red, a green test: $out"
  [ "$out" = "== $d/good-test.sh"$'\n'"ran good" ] || die "make $t-red runs more than its test: $out"
  if out=$(make -s "$t-red" FILES="$d/bad-test.sh $d/good-test.sh" 2>&1); then die "make $t-red passes a red test: $out"; fi
  [ "$(grep -c '^ran ' <<<"$out")" = 2 ] || die "make $t-red does not run every file: $out"
  out=$(make -s "$t-red" FILES="$d/good-test.sh $d/x.py" 2>&1) || die "make $t-red, other files: $out"
  grep -q "::warning::$t: not configured" <<<"$out" || die "make $t-red, other files, does not run make $t: $out"
done
# The checksums stay out: a changed acceptance test is not red because of them.
cp acceptance/SHA256SUMS "$tmp/sums"
echo "$(printf '0%.0s' {1..64})  acceptance/good-test.sh" >acceptance/SHA256SUMS
if make -s acceptance >/dev/null 2>&1; then die "make acceptance passes a wrong checksum"; fi
out=$(make -s acceptance-red FILES=acceptance/x.py 2>&1) || die "make acceptance-red checks the checksums: $out"
cp "$tmp/sums" acceptance/SHA256SUMS
rm -f {scripts,acceptance}/{good,bad}-test.sh
echo "== scripts/release-version-test.sh ($mode)"
scripts/release-version-test.sh
echo "== scripts/maintenance-check-test.sh ($mode)"
scripts/maintenance-check-test.sh
echo "== scripts/weekly-checks-test.sh ($mode)"
bash scripts/weekly-checks-test.sh
if [ "$mode" != local-no-image ]; then
  echo "== scripts/dockerhub-describe-test.sh ($mode)"
  scripts/dockerhub-describe-test.sh
  echo "== scripts/image-tags-test.sh ($mode)"
  bash scripts/image-tags-test.sh
fi
echo "template check $mode: ok"
