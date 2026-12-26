<p align="center">
  <a href="https://github.com/__OWNER__/__PROJEKT__/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/__OWNER__/__PROJEKT__/actions/workflows/ci.yml/badge.svg?branch=main"></a>
  <a href="https://github.com/__OWNER__/__PROJEKT__/releases"><img alt="Release" src="https://img.shields.io/github/v/release/__OWNER__/__PROJEKT__"></a>
  <a href="https://hub.docker.com/r/__DOCKERHUB_NS__/__PROJEKT__"><img alt="Docker pulls" src="https://img.shields.io/docker/pulls/__DOCKERHUB_NS__/__PROJEKT__"></a>
  <a href="LICENSE"><img alt="License" src="https://img.shields.io/github/license/__OWNER__/__PROJEKT__"></a>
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

Images: `ghcr.io/__OWNER_LC__/__PROJEKT__` and `docker.io/__DOCKERHUB_NS__/__PROJEKT__`.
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
  ghcr.io/__OWNER_LC__/__PROJEKT__:<X.Y>.x
```

### B: Docker Compose

```yaml
services:
  __PROJEKT__:
    image: ghcr.io/__OWNER_LC__/__PROJEKT__:<X.Y>.x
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
[Configuration](https://github.com/__OWNER__/__PROJEKT__/wiki/Configuration).

## Deploy on BastelPi

[`deploy/bastelpi/compose.yml`](deploy/bastelpi/compose.yml) is a Portainer stack for the
BastelPi: add it in Portainer as a stack from this repository. Set the stack variable `TAG`
to the version to run, e.g. `<X.Y>.x`; `PORT` (default `8080`) and `BIND` (default
`127.0.0.1`) change the published port.

## Links

- [Wiki](https://github.com/__OWNER__/__PROJEKT__/wiki): <keywords, e.g. installation, reverse proxy, things to note, configuration>
- [CHANGELOG](CHANGELOG.md)
- [Releases](https://github.com/__OWNER__/__PROJEKT__/releases)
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
| `make scan` | Vulnerability scan of the built image with [Grype](https://github.com/anchore/grype); never fails |

<Build specifics in a few sentences.>

A target that is not configured warns; on a maintenance run (branch `maint/X.Y.Z`, tag
`X.Y.Z`, or `MAINTENANCE=1`) it fails, and `audit` reports without failing. CI logs are
public: there `scan` lists only vulnerabilities with a fix; run locally, it lists all.

CI and nightly pull from Docker Hub signed in, so the pulls count against the account,
not the runner's shared anonymous limit:

| Name | Kind | Purpose |
|---|---|---|
| `DOCKERHUB_PULL_USERNAME`, `DOCKERHUB_PULL_TOKEN` | repository secrets | Docker Hub login for pulls; token only with "Public Repo Read-only"; without them the pulls stay anonymous |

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

## License

[<License name>](LICENSE) (`__SPDX__`). <What else it covers, e.g. images and documentation.>
