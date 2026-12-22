# Changelog

Release sections are headed `## X.Y`.

## Unreleased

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
