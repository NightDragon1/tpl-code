# Changelog

Release sections are headed `## X.Y`.

## Unreleased

- CI: run names carry no '#' any more ("PR <n>", "Run <n>"), so Forgejo links
  the whole name to the run; the nightly watchdog leaves release runs alone by
  the workflow path instead of the workflow name.
- CI: on documentation-only pull requests the required jobs lint, test and
  acceptance run and succeed at once instead of being skipped, so Forgejo
  auto-merge no longer waits (#20).
