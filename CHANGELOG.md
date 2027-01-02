# Changelog

Release sections are headed `## X.Y`, maintenance releases `## X.Y.Z` (Z >= 1).

## Unreleased

- User documentation describes only the current release: `make docs-current`, part of
  `make check` and of the job secrets, stops markers such as "(new in 1.4)". On a maintenance
  release it only warns.
- Docker Hub text: relative links go to the release tag instead of `main`; CHANGELOG, LICENSE
  and images stay on `main`.
- Renovate rebases its branches only on conflicts.
- `make upgrade`: after each release candidate it also runs with that one as the start
  (comment in the Makefile).
- CI: if the last commit of a pull request is a red test (Expected-Red), only its own tests run
  (`make test-red`, `make acceptance-red`) and lint stays red until the fix follows.
- CI: the secret scan of a pull request reads every commit, not only the diff. Every secret scan,
  the weekly one too, is red when git cannot read the commits (scripts/secret-scan.sh); a push to
  `main` whose commit before is gone scans the whole history.
- `make test` runs all script tests, so they also run before every commit; the two long ones
  locally only when their own files have changed.
- No all-clear without files, scan or tests. CI: files below a folder `fixtures/` count as code,
  a change there runs the tests. Maintenance check: a release that could not be scanned makes
  the run red and the issue stays open; started by hand with TOKEN it needs GITHUB_SERVER_URL
  and GITHUB_REPOSITORY, server and repository never come from the remote origin then. RC
  cleanup: release candidates go only once the final release has its files.
- Release (GitHub): images on ghcr.io are always public. The job verify reads them without a
  login; if the package is private, the run stops before the GitHub release and names the link
  to change it. After that "Re-run failed jobs" goes on.
- Maintenance release: the CHANGELOG section starts with why it exists ("Maintenance release for
  X.Y: ..."); scripts/release-version.sh fails without it before the tag and warns in the
  release run. The release run closes the maintenance issue also for the older series, closes
  the issues named as `(fixes #12)`, each with a link to the release, and deletes the branch
  `maint/X.Y.Z` if its head is the released commit.
- Two maintained series: maintenance releases for the newest series and the one before it.
  `X.x` and the new image tag `latest` stay on the highest release, only `X.Y.x` moves with
  the older series; so do the latest mark on GitHub, the Docker Hub text and the closing of
  the maintenance issue. scripts/image-tags.sh checks every moving tag after each release.
- Release: the short image tag X (such as `1`) moves together with `X.x`, only without a
  higher final release in X. scripts/image-tags.sh checks it too.
- Maintenance check: vulnerabilities every night in both releases, a comment to the owner
  for a new critical one. New workflow Weekly (weekly.yml, Friday afternoon): releases still
  readable, signed and starting, secrets in the history, logins, end of support
  (endoflife.date), and all other updates, due once the release is over 30 days old.
- Renovate runs every Friday instead of once a month.
- README, SECURITY and the Docker Hub text explain the tags and the supported releases.
- New workflow RC cleanup (rc-cleanup.yml, scripts/rc-cleanup.sh), manual only: lists the
  release candidates of versions that are final and, with `delete`, removes their releases
  and images (ghcr.io, Docker Hub) with their signatures. On ghcr.io orphans go too, parts
  that no tagged image needs. Git tags and the images in the local registry stay.
  A 404 while deleting counts as deleted only if the entry is gone: GitHub also answers
  404 when the right to delete is missing (role Admin on the package).
  On Forgejo the job delete was skipped for everybody; now the owner and `claude-mcp` can
  delete, and for any other account the run is red.
- CI: a push to main that touches documentation only ends early, like a pull request, if
  the commit before is green. Every push to main has its own concurrency group. A file
  moved from the code into the documentation counts as code.
- CI: the merge back of a maintenance release comes from a branch `backmerge/X.Y.Z`; its
  commit is checked once instead of twice.
- Gate before every commit: one line when green; when red only what failed, the whole
  output is in `commit-gate.log` in the git directory.
- New projects start with an empty CHANGELOG instead of the entries of the template.
- LICENSE: new projects get the full license text again; new-project.sh looks for the
  sentence of the placeholder, which had changed. The template CI checks it.
- Release (Forgejo): a run again stops when the release of the tag already has files,
  instead of attaching every file a second time.
- Deny rules for Claude Code (.claude/settings.json): `--no-verify` and `-n` of git
  commit and the ways to delete or overwrite a remote branch, in every position and with
  `git -C`; rm -rf outside the project, docker prune and rm; writing acceptance/SHA256SUMS.
- make sums-add (scripts/sums-add.sh) lists new acceptance tests; the checksum of a changed
  one is up to the reviewer.
- Release (Forgejo): final tags belong to the owner and the reviewer, who may set one by
  creating the release; the release run then fills that release in instead of failing.
- make shipped (scripts/shipped.sh), part of `make check` and of the CI job test: red when
  the shipped bundle contains an npm package that is only in devDependencies.
- Maintenance check: updates that Renovate lists under "Awaiting Schedule" are named as
  not due, like those in the waiting time. The filled values are quoted: a value with a
  blank or a bracket no longer breaks the script.
- make guard (scripts/check-guard.sh), part of `make check` and of the CI job
  lint: stops a deleted test file, a newly skipped test and a linter silenced
  without a reason on the same line; warns when a check line leaves a test file.
  Exception: the commit trailer `Guard-Allow: <reason>`, which the guard lists.
  It also runs for a commit with `Expected-Red`.
- CI: shellcheck 0.12.0; its new pipefail warnings (SC2337) are fixed.
- cosign 3.1.7: signatures without a transparency log are verified with
  `--rekor-threshold=0` (release notes, README, SECURITY); verifying them needs
  cosign 3.1.7 or newer. A release image that is missing or not readable now
  marks the maintenance check as incomplete.
- Maintenance check (scripts/maintenance-check.sh): the nightly run keeps one
  issue "Maintenance: updates due" for the last final release; a final release
  closes it. 0.x releases are final here too; major updates and digest updates (same
  version, new digest) alone are not due.
- Renovate: the release tools pinned in the workflows (gitleaks, shellcheck,
  cosign, actionlint, Grype) get updates for version and checksum. VERSION is now
  the release tag (with v).
- make: a target is configured, "not configured" (warning; red on maintenance
  runs) or "not applicable: <reason>". New targets smoke, upgrade and scan
  (Grype); the CI job full runs them and e2e.
- make audit: the command is set in the variable AUDIT; on maintenance runs
  findings do not fail it and the CI shows no list.
- Release: maintenance releases X.Y.Z from a branch `maint/X.Y.Z` (CI runs on
  pushes to it). The run stops before the build without the predecessor or with a
  higher final release.
- Release: new moving tags X.Y.x and X.x beside the image tag X, the version tag
  itself is never moved.
- Release (GitHub): the image description is set as the last step of publish, with
  one approval; a failure there is a warning.
- Gate before every commit: `make hooks` installs a pre-commit hook (gitleaks on
  the staged changes) and a commit-msg hook (`make check`: build, lint, test,
  checksums of the acceptance tests). A commit with the trailer
  `Expected-Red: <ID>` may be red and changes test files only. Claude Code
  installs the hooks at the start of every session (`.claude/settings.json`).
- CI: run names carry no '#' any more ("PR <n>", "Run <n>"), so Forgejo links
  the whole name to the run; the nightly watchdog leaves release runs alone by
  the workflow path instead of the workflow name.
- CI: on documentation-only pull requests the required jobs lint, test and
  acceptance run and succeed at once instead of being skipped, so Forgejo
  auto-merge no longer waits (#20).
