#!/usr/bin/env bash
# SPDX-FileCopyrightText: __JAHR__ __OWNER__
# SPDX-License-Identifier: __SPDX__
#
# Template only; removed from every project it makes. Turns a fresh copy of a
# template into a project, the same way for new-project.sh (tpl-concept) and
# for the template check of this repository (scripts/template-check.sh):
#   template-fill.sh code|concept forgejo|github DIR
# DIR is a git work tree of tpl-code (code) or tpl-concept (concept); the
# script stages its changes and never commits or pushes. Needs PROJEKT, OWNER,
# OWNER_LC, DOCKERHUB_NS, JAHR, SPDX and IMAGE in the environment.
#   concept   bootstrap/ goes.
#   code      the template-only files go; X.forgejo.md becomes X.md (forgejo)
#             or goes (github).
#   code, forgejo (new-project.sh --local): release.yml and
#             dockerhub-describe.yml go, .github/workflows moves to
#             .forgejo/workflows, yq (mikefarah, v4) removes every permissions
#             block and points "uses: ./.github/workflows/..." to the new place.
#             Forgejo warns about permissions it does not apply.
#   all       __PROJEKT__ and the other placeholders are replaced.
# Then it checks and stops with exit 1 unless: no placeholder is left; code:
# .forge is the forge; code, forgejo: no Markdown file names github.com/ or
# ghcr.io, there is no .github/workflows, no "permissions:" and no
# ./.github/workflows/ under .forgejo/workflows.
# Run it from a copy outside DIR: it deletes itself from DIR.
set -euo pipefail
die() { echo "error: $*" >&2; exit 1; }
[ $# -eq 3 ] || die "usage: template-fill.sh code|concept forgejo|github DIR"
kind=$1 forge=$2 dir=$3
case $kind in code | concept) ;; *) die "kind must be code or concept, not '$kind'" ;; esac
case $forge in forgejo | github) ;; *) die "forge must be forgejo or github, not '$forge'" ;; esac
for v in PROJEKT OWNER OWNER_LC DOCKERHUB_NS JAHR SPDX IMAGE; do
  [ -n "${!v:-}" ] || die "$v is not set"
done
placeholders='__(PROJEKT|OWNER|OWNER_LC|DOCKERHUB_NS|JAHR|SPDX|FORGE|IMAGE)__'
template_only=(scripts/template-fill.sh scripts/template-check.sh .github/workflows/template.yml)
wf=.forgejo/workflows
cd "$dir"
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || die "$dir is no git work tree"

gone() { # path: out of the index and the work tree
  git rm -rq --cached --ignore-unmatch -- "$1"
  rm -rf -- "$1"
}

if [ "$kind" = concept ]; then
  gone bootstrap
else
  for f in "${template_only[@]}"; do gone "$f"; done
  mapfile -d '' variants < <(git ls-files -z -- '*.forgejo.md')
  [ "${#variants[@]}" -gt 0 ] || die "no *.forgejo.md in $dir (template too old?)"
  for v in "${variants[@]}"; do
    if [ "$forge" = forgejo ]; then git mv -f "$v" "${v%.forgejo.md}.md"; else git rm -qf "$v"; fi
  done
  if [ "$forge" = forgejo ]; then
    yq --version 2>/dev/null | grep -qE 'mikefarah/yq.* v4\.' ||
      die "yq v4 (github.com/mikefarah/yq) is missing; it edits the workflows"
    gone .github/workflows/release.yml
    gone .github/workflows/dockerhub-describe.yml
    [ -d .github/workflows ] || die "$dir has no .github/workflows"
    [ ! -e "$wf" ] || die "$dir has $wf already"
    mkdir -p .forgejo
    git mv .github/workflows "$wf"
    shopt -s nullglob
    for f in "$wf"/*.yml "$wf"/*.yaml; do
      # shellcheck disable=SC2016 # yq expression, not shell
      yq -i 'del(.permissions) | del(.jobs[].permissions) |
        with(.jobs[] | select(has("uses")); .uses |= sub("^\./\.github/workflows/"; "./.forgejo/workflows/"))' "$f"
    done
    shopt -u nullglob
    git add -A -- "$wf"
  fi
fi

mapfile -d '' files < <(git grep -lzE "$placeholders" || true)
if [ "${#files[@]}" -gt 0 ]; then
  sed -i -e "s|__PROJEKT__|$PROJEKT|g" -e "s|__OWNER_LC__|$OWNER_LC|g" -e "s|__OWNER__|$OWNER|g" \
    -e "s|__DOCKERHUB_NS__|$DOCKERHUB_NS|g" -e "s|__JAHR__|$JAHR|g" -e "s|__SPDX__|$SPDX|g" \
    -e "s|__FORGE__|$forge|g" -e "s|__IMAGE__|$IMAGE|g" "${files[@]}"
fi
git add -A

# Checks: nothing is pushed unless they pass.
if git grep -nE "$placeholders" >&2; then die "placeholders left in $dir (lines above)"; fi
if [ "$kind" = code ]; then
  [ "$(cat .forge 2>/dev/null)" = "$forge" ] || die ".forge in $dir is not '$forge' (does the template have .forge with __FORGE__?)"
  if [ "$forge" = forgejo ]; then
    if git grep -nE 'github\.com/|ghcr\.io' -- '*.md' >&2; then
      die "Markdown files of $dir name github.com/ or ghcr.io (lines above)"
    fi
    [ ! -e .github/workflows ] || die "$dir still has .github/workflows"
    if grep -rnE '^[[:space:]]*permissions:' "$wf" >&2; then die "permissions left under $wf (lines above)"; fi
    if grep -rnF './.github/workflows/' "$wf" >&2; then die "uses of ./.github/workflows/ left under $wf (lines above)"; fi
  fi
fi
echo "$kind: filled for $forge"
