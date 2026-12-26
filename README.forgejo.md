<p align="center">
  <a href="https://git.services.shgnet:11110/__OWNER__/__PROJEKT__/actions?workflow=ci.yml"><img alt="CI" src="https://git.services.shgnet:11110/__OWNER__/__PROJEKT__/actions/workflows/ci.yml/badge.svg?branch=main"></a>
  <a href="https://hub.docker.com/r/__DOCKERHUB_NS__/__PROJEKT__"><img alt="Docker pulls" src="https://img.shields.io/docker/pulls/__DOCKERHUB_NS__/__PROJEKT__"></a>
  <a href="LICENSE"><img alt="License" src="https://img.shields.io/static/v1?label=license&amp;message=__SPDX__&amp;color=blue"></a>
  <img alt="Platforms" src="https://img.shields.io/badge/platforms-amd64%20%7C%20arm64-blue">
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/logo-dark.svg">
    <img alt="<Product name> logo" src="assets/logo-light.svg" width="160">
  </picture>
</p>

# <Full product name>

<2-3 sentences: what it is, for whom, what makes it special.>

Run it only <where it may run, e.g. in a LAN or behind a VPN>. <Who terminates TLS, e.g. a
reverse proxy.> <What is never exposed, e.g. the Docker socket.>

> Use the newest release. Only the two newest version series are checked for vulnerabilities:
> the newest one gets every fix, the one before it only fixes for high and critical ones.
> Older releases are not checked any more and get no fixes.

## Architecture

![<Detailed alt text: every part, what it talks to and over which protocol.>](assets/architecture.svg)

## Quick start

Images: `dockerreg.services.shgnet:11001/__OWNER_LC__/__PROJEKT__` and
`docker.io/__DOCKERHUB_NS__/__PROJEKT__` (Docker Hub only with `PUBLISH_FROM_FORGEJO`).
Which tag to use:

| Tag | Points to |
|---|---|
| `<X.Y>` or `<X.Y.Z>` | exactly this release, never moves |
| `<X.Y>.x` | the newest release of this series, with its fixes |
| `1.x` or `1` | the newest release of version 1 |
| `latest` | the newest release of all; it also moves to a new major version, so better use `1.x` |

Versions 0.x and release candidates have only their exact tag.

### A: docker run

```sh
docker run -d --name __PROJEKT__ --restart unless-stopped \
  --read-only --cap-drop ALL --security-opt no-new-privileges \
  --memory <limit> --pids-limit <limit> \
  -p 127.0.0.1:<port>:<port> \
  -v __PROJEKT__-data:/data \
  dockerreg.services.shgnet:11001/__OWNER_LC__/__PROJEKT__:<X.Y>.x
```

### B: Docker Compose

```yaml
services:
  __PROJEKT__:
    image: dockerreg.services.shgnet:11001/__OWNER_LC__/__PROJEKT__:<X.Y>.x
    restart: unless-stopped
    read_only: true
    cap_drop: [ALL]
    security_opt: [no-new-privileges:true]
    mem_limit: <limit>
    pids_limit: <limit>
    ports: ["127.0.0.1:<port>:<port>"]
    volumes: [data:/data]
volumes:
  data:
```

<Ready-made Compose files: relative link to the directory in this repository.>

## First steps

1. <Open the web interface or run the first command.>
2. <Sign in, e.g. with the initial password from the log.>
3. <Change the password.>
4. <Create the first object, up to the first real use.>

## Important variables

| Variable | Default | Purpose |
|---|---|---|
| `<NAME>` | `<value>` | <purpose> |

<One table per part, only the 4-8 most important variables.> All variables:
[Configuration](https://git.services.shgnet:11110/__OWNER__/__PROJEKT__/wiki/Configuration).

## Deploy on BastelPi

[`deploy/bastelpi/compose.yml`](deploy/bastelpi/compose.yml) is a Portainer stack for the
BastelPi: add it in Portainer as a stack from this repository. Set the stack variable `TAG`
to the version to run, e.g. `<X.Y>.x`; `PORT` (default `8080`) and `BIND` (default
`127.0.0.1`) change the published port.

## Links

- [Wiki](https://git.services.shgnet:11110/__OWNER__/__PROJEKT__/wiki): <keywords, e.g. installation, reverse proxy, things to note, configuration>
- [CHANGELOG](CHANGELOG.md)
- [Releases](https://git.services.shgnet:11110/__OWNER__/__PROJEKT__/releases)
- [Security policy](SECURITY.md)

## Development

Requirements: <tools with versions, e.g. Go 1.x, Node.js xx, Docker with Buildx>.

| Command | Does |
|---|---|
| `make build` | Builds <what> |
| `make lint` | Runs the linters |
| `make test` | Tests of the changed packages |
| `make test-all` | All tests |
| `make acceptance` | Checks the checksums, then runs the acceptance tests |
| `make e2e` | End-to-end tests |
| `make audit` | Vulnerability scan of the dependencies |
| `make image` | Builds the image for the local platform |
| `make smoke` | Starts the built image and checks that it gets healthy |
| `make upgrade` | Moves the data of the last final release to this state and checks it |
| `make scan` | Vulnerability scan of the built image with Grype; never fails |

<Build specifics in a few sentences.>

A target that is not configured warns; on a maintenance run (branch `maint/X.Y.Z`, tag
`X.Y.Z`, or `MAINTENANCE=1`) it fails, and `audit` reports without failing. CI logs are
public: there `scan` lists only vulnerabilities with a fix; run locally, it lists all.

## Release from Forgejo

`release-local.yml` releases this project from Forgejo. It runs only on Forgejo and only
with the repository variable `LOCAL_RELEASE` = `true`. A tag `v*` runs the full CI, builds
`linux/amd64` and `linux/arm64` in the runner's dind and pushes them to
`dockerreg.services.shgnet:11001/__OWNER_LC__/__PROJEKT__`, signs each image and attaches an
SBOM attestation with the owner's cosign key and verifies both with `cosign.pub`. Only
then, with `PUBLISH_FROM_FORGEJO` = `true`, it copies the image index unchanged (same
digest, no tag yet) to `docker.io/__DOCKERHUB_NS__/__PROJEKT__`, signs and attests it there
with the same key and an entry in the public Sigstore transparency log (Rekor), verifies
both and only then sets the tags there; if anything fails before the copy, nothing
reaches Docker Hub, and a failed signature there leaves no tag. Then it creates the
Forgejo release with the SBOMs and last, for a final version, sets the Docker Hub
description, so a failure there cannot stop the release. A manual start is a dry run without login, push or signature. Forgejo has no environment
approval: the protected tags `v*` are the gate: a final tag only by the owner and
`claude-mcp`, an RC tag also by `claude-code`.

| Name | Kind | Purpose |
|---|---|---|
| `LOCAL_RELEASE` | variable | `true` turns the workflow on |
| `PUBLISH_FROM_FORGEJO` | variable | `true` also publishes on Docker Hub |
| `REGISTRY_USER`, `REGISTRY_PASSWORD` | user secrets | login to the local registry |
| `COSIGN_PRIVATE_KEY`, `COSIGN_PASSWORD` | user secrets | cosign key pair of the owner |
| `DOCKERHUB_USERNAME`, `DOCKERHUB_TOKEN` | user secrets | Docker Hub push, token with Read & Write, only with `PUBLISH_FROM_FORGEJO` |
| `DOCKERHUB_DESCRIBE_TOKEN` | user secret | Docker Hub description and deletion of old release candidates, token with Read, Write, Delete; without it the description step checks the texts and skips with a warning |
| `DOCKERHUB_PULL_USERNAME`, `DOCKERHUB_PULL_TOKEN` | repository secrets | CI and nightly pull from Docker Hub signed in, against the account's limit; token only with "Public Repo Read-only"; without them the pulls stay anonymous |

The release secrets are user secrets of the owner in Forgejo and hold for every repo;
only the two pull secrets are set per repo. One cosign key pair serves all projects:
`cosign.pub` in this repository is its public key, `cosign.key` and its password are the user secrets and
are never committed. If `cosign.pub` is not a public key, the workflow stops before
anything is built. In the local registry the signatures are not in a transparency log,
so verification there skips the log check (cosign 3.1.7 or newer):

```sh
cosign verify --key cosign.pub --rekor-threshold=0 dockerreg.services.shgnet:11001/__OWNER_LC__/__PROJEKT__:<X.Y>
cosign verify-attestation --key cosign.pub --rekor-threshold=0 --type spdxjson <image@platform digest>
```

On Docker Hub each signature and attestation is also in the public Rekor log, so
verification checks the key and the log:

```sh
cosign verify --key cosign.pub docker.io/__DOCKERHUB_NS__/__PROJEKT__:<X.Y>
cosign verify-attestation --key cosign.pub --type spdxjson docker.io/__DOCKERHUB_NS__/__PROJEKT__@<platform digest>
```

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
languages and base images, whether the releases still start and are signed, tags, secrets,
logins and other updates. Those are due once the release is over 30 days old. Major updates
and digest updates (same version, new digest) alone are not due.
`scripts/maintenance-check.sh` shows the same locally, plus vulnerabilities without a fix.
The local registry allows anonymous pull, so the runs check the published images there too.

## Old release candidates

`rc-cleanup.yml` (manual, from `main`) removes the release candidates `X.Y-rcN` once the
release `X.Y` exists: the Forgejo release and, with `PUBLISH_FROM_FORGEJO`, the images with
their signatures on Docker Hub. Without `delete` it only lists; only the owner and
`claude-mcp` can delete. Deleted is final; never start it while a release runs. The git
tags stay, and so do the images in the local registry: the owner deletes them by hand.

## License

[<License name>](LICENSE) (`__SPDX__`). <What else it covers, e.g. images and documentation.>
