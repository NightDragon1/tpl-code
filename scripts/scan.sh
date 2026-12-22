#!/usr/bin/env bash
# SPDX-FileCopyrightText: __JAHR__ __OWNER__
# SPDX-License-Identifier: __SPDX__
#
# make scan: Grype on the built images, never red (the findings are judged in
# the report to the owner). CI logs are public, so the CI shows only
# vulnerabilities with an available fix; a local run shows all.
#   scan.sh IMAGE...
set -uo pipefail
warn() { echo "::warning::scan: $*"; }
command -v grype >/dev/null || { warn "grype is not installed, nothing scanned"; exit 0; }
opts=(-q)
if [ -n "${CI:-}${GITHUB_ACTIONS:-}" ]; then
  opts+=(--only-fixed)
  echo "scan: only vulnerabilities with a fix; 'make scan' run locally shows all"
fi
for image in "$@"; do
  if ! docker image inspect "$image" >/dev/null 2>&1; then warn "no image $image (make image)"; continue; fi
  grype "${opts[@]}" "docker:$image" || warn "grype failed on $image"
done
exit 0
