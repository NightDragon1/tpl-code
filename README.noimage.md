<p align="center">
  <a href="https://git.services.shgnet:11110/__OWNER__/__PROJEKT__/actions?workflow=ci.yml"><img alt="CI" src="https://git.services.shgnet:11110/__OWNER__/__PROJEKT__/actions/workflows/ci.yml/badge.svg?branch=main"></a>
  <a href="LICENSE"><img alt="License" src="https://img.shields.io/static/v1?label=license&amp;message=__SPDX__&amp;color=blue"></a>
</p>

# <Full product name>

<2-3 sentences: what the scripts or the library do, for whom, where they run.>

> Use the newest release. Only the two newest version series are checked for vulnerabilities:
> the newest one gets every fix, the one before it only fixes for high and critical ones.
> Older releases are not checked any more and get no fixes.

## Run a script

Scripts run straight from this repository, pinned to a release tag:

```sh
curl -fsSL https://git.services.shgnet:11110/__OWNER__/__PROJEKT__/raw/tag/<tag>/<path> | bash
```

- Use a tag such as `v1.0`; `main` only for testing (`raw/branch/main/<path>`).
- Public repositories on this Forgejo are readable without a login.
- The target host needs the root CA of the private PKI in its trust store, or `curl`
  refuses the certificate.
- Arguments go after `bash -s --`, e.g. `... | bash -s -- --help`.

## Scripts

| Script | Does |
|---|---|
| `<path>` | <what it does, its arguments> |

## Verify a release

Every tag `v*` makes a Forgejo release with the source archive
`__PROJEKT__-<tag>.tar.gz`, `SHA256SUMS` over the archive and the signature
`SHA256SUMS.sigstore.json` (the owner's cosign key, no transparency log). Verification needs cosign 3.1.7 or newer:

```sh
cosign verify-blob --key cosign.pub --rekor-threshold=0 \
  --bundle SHA256SUMS.sigstore.json SHA256SUMS
sha256sum -c SHA256SUMS
```

## Links

- [Wiki](https://git.services.shgnet:11110/__OWNER__/__PROJEKT__/wiki)
- [CHANGELOG](CHANGELOG.md)
- [Releases](https://git.services.shgnet:11110/__OWNER__/__PROJEKT__/releases)
- [Security policy](SECURITY.md)

## Development

Requirements: bash, <other tools with versions>.

| Command | Does |
|---|---|
| `make lint` | Runs the linters (CI also runs shellcheck on every `*.sh`) |
| `make test` | Tests of the changed parts |
| `make test-all` | All tests |
| `make acceptance` | Checks the checksums, then runs the acceptance tests |
| `make e2e` | End-to-end tests |
| `make audit` | Vulnerability scan of the dependencies |
| `make smoke`, `make upgrade` | Checks of the built and of the upgraded state, or not applicable |

A target that is not configured warns; on a maintenance run (branch `maint/X.Y.Z`, tag
`X.Y.Z`, or `MAINTENANCE=1`) it fails, and `audit` reports without failing.

## Release from Forgejo

`release-files.yml` releases this project from Forgejo. It runs only on Forgejo and only
with the repository variable `LOCAL_RELEASE` = `true`. A tag `v*` runs the full CI,
packs the tag with `git archive` (prefix `__PROJEKT__-<tag>/`), writes `SHA256SUMS`,
signs it with the owner's cosign key without a transparency log, verifies the signature
with `cosign.pub` in the same run and creates the Forgejo release with the three files.
There is no image, no registry and no switch per project. Forgejo has no environment
approval: the protected tags `v*` are the gate: a final tag only by the owner and
`claude-mcp`, an RC tag also by `claude-code`.

| Name | Kind | Purpose |
|---|---|---|
| `LOCAL_RELEASE` | variable | `true` turns the workflow on |
| `COSIGN_PRIVATE_KEY`, `COSIGN_PASSWORD` | user secrets | cosign key pair of the owner |

## Maintenance releases

A maintenance release `X.Y.Z` brings only updates, security fixes and small bug fixes to one
of the two newest series, in the older one only fixes for high and critical vulnerabilities: branch
`maint/X.Y.Z` from its tag, section `## X.Y.Z` in the CHANGELOG that starts with why the
release exists ("Maintenance release for X.Y: ...", checked by
`scripts/release-version.sh`), tag `vX.Y.Z` without a release candidate, then a pull request
back to `main` from a branch `backmerge/X.Y.Z`, so that its commit is checked once. The issue
"Maintenance: updates due" is open while something is due; the next release closes it with a link,
one of the older series only if nothing of the weekly check is open. The release run also closes
the issues that the CHANGELOG section names as `(fixes #12)` and deletes `maint/X.Y.Z`. The
nightly run looks for vulnerabilities and names the owner in a comment
when a critical one has a fix. Every Friday `weekly.yml` adds the rest: end of support of
languages and base images, whether the releases are signed, secrets, logins and
other updates. Those are due once the release is over 30 days old. Major updates
and digest updates (same version, new digest) alone are not due.
`scripts/maintenance-check.sh` shows the same locally, plus vulnerabilities without a fix.

## License

[<License name>](LICENSE) (`__SPDX__`). <What else it covers, e.g. documentation.>
