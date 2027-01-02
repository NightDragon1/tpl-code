# SPDX-FileCopyrightText: __JAHR__ __OWNER__
# SPDX-License-Identifier: __SPDX__
#
# Fixed targets: the interface between CI, agent and project. Phase 2b fills
# in the commands per technology; examples in the comments. Three states:
#   configured      a command
#   not configured  $(TODO): a warning, exit 0; red on a maintenance run
#                   (MAINTENANCE=1: the CI on maint/** and on a tag X.Y.Z)
#   not applicable  $(call NA,reason without commas): always passes
# check is the gate before every commit (scripts/commit-gate.sh, make hooks).
# It leaves out the acceptance tests, which stay red until their part is built,
# and checks only that they are unchanged. Keep it under 2 minutes.
.PHONY: build lint test test-scripts test-red test-all acceptance acceptance-red sums sums-add guard docs-current check shipped hooks e2e audit audit-deps image image-all sbom stubs smoke upgrade scan

export MAINTENANCE
TODO = @msg="$@: not configured"; if [ "$(MAINTENANCE)" = 1 ]; then echo "::error::$$msg"; exit 1; fi; echo "::warning::$$msg"
NA = @echo "$@: not applicable: $(if $(1),$(1),$(error $@: not applicable needs a reason))"

# audit: the dependency scan in AUDIT (e.g. govulncheck ./... && npm audit --omit=dev)
# or the reason in AUDIT_NA. A maintenance run never fails on its findings.
AUDIT =
AUDIT_NA =
export AUDIT AUDIT_NA

# shipped: no npm package only for development in the shipped bundle. SHIPPED
# prints the modules of the bundle (scripts/shipped.sh), or the reason in
# SHIPPED_NA (e.g. no bundler).
SHIPPED =
SHIPPED_LOCK =
SHIPPED_NA =
export SHIPPED SHIPPED_LOCK SHIPPED_NA

build:     ; $(TODO)   # go build ./... | npm run build
lint:      ; $(TODO)   # golangci-lint run | ruff check .
test: test-scripts
	$(TODO)   # go test -race $(PKGS)
# The tests of scripts/; the long ones side by side.
test-scripts:
	@bash scripts/commit-gate-test.sh
	@bash scripts/check-guard-test.sh
	@bash scripts/shipped-test.sh
	@bash scripts/sums-add-test.sh
	@bash scripts/ci-scope-test.sh
	@bash scripts/docs-current-test.sh
	@bash scripts/secret-scan-test.sh
	@bash scripts/release-version-test.sh
	@bash scripts/weekly-checks-test.sh
	@bash scripts/image-tags-test.sh   # image-only
	@bash scripts/dockerhub-describe-test.sh   # image-only
	@$(MAKE) --no-print-directory -j2 -Otarget long-test-rc-cleanup long-test-maintenance-check
# Always in the CI, locally only when the script or its test differs from HEAD.
long-test-%:
	@if [ "$$CI" = true ] || ! git diff --quiet HEAD -- scripts/$*.sh scripts/$*-test.sh; then \
	  bash scripts/$*-test.sh; else echo "$*-test.sh: unchanged, runs in the CI"; fi
# Only the tests in FILES: the CI runs these two on a red test commit (Expected-Red,
# scripts/ci-scope.sh), acceptance-red without the checksums. Shell tests run alone.
# For everything else phase 2b fills in the command, e.g. go test only of the packages
# of FILES; until then all tests run.
RED = $(if $(and $(FILES),$(if $(filter-out %-test.sh,$(FILES)),,1)),rc=0; for t in $(FILES); do echo "== $$t"; bash "$$t" || rc=1; done; exit $$rc,$(1))
test-red:  ; @$(call RED,$(MAKE) --no-print-directory test)
acceptance-red: ; @$(call RED,$(MAKE) --no-print-directory -o sums acceptance)
test-all:  ; $(TODO)   # go test -race ./...
e2e:       ; $(TODO)   # npx playwright test
audit:     ; @scripts/audit.sh
shipped:   ; @scripts/shipped.sh
image:     ; $(TODO)   # docker build -t __PROJEKT__:test .
smoke:     ; $(TODO)   # start __PROJEKT__:test and wait until it is healthy
# upgrade starts from the last final release; after each release candidate the target
# also runs with that one as the start (UPGRADE_FROM=X.Y-rcN).
upgrade:   ; $(TODO)   # start the last final release with data, move to __PROJEKT__:test, check the data
scan:      ; @scripts/scan.sh __PROJEKT__:test   # image-only
image-all: ; @echo "image-all: not configured yet"   # docker buildx build --platform linux/amd64,linux/arm64 -t __PROJEKT__:test .
sbom:      ; @echo "sbom: not configured yet"   # syft __PROJEKT__:test -o spdx-json
stubs:     ; @echo "stubs: not configured yet"   # test that lists open 501 stubs and fails if any remain
acceptance: sums
	$(TODO)   # <acceptance tests>
sums:      ; @if [ -s acceptance/SHA256SUMS ]; then sha256sum --quiet -c acceptance/SHA256SUMS; fi
# New acceptance tests only: a changed one stays red until the supervisor confirms it.
sums-add:  ; @bash scripts/sums-add.sh $(FILES)
guard:     ; @bash scripts/check-guard.sh
# User documentation describes only the current release (README, docs/, Docker Hub text).
docs-current: ; @bash scripts/docs-current.sh
check:     build lint test shipped sums guard docs-current
hooks:     ; @bash scripts/commit-gate.sh install
