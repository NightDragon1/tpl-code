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

## Architecture

![<Detailed alt text: every part, what it talks to and over which protocol.>](assets/architecture.svg)

## Quick start

Images: `ghcr.io/__OWNER_LC__/__PROJEKT__` and `docker.io/__DOCKERHUB_NS__/__PROJEKT__`.
Tags: `1` (newest 1.x) and the exact version such as `<X.Y>`; there is no `latest`.

### A: docker run

```sh
docker run -d --name __PROJEKT__ --restart unless-stopped \
  --read-only --cap-drop ALL --security-opt no-new-privileges \
  --memory <limit> --pids-limit <limit> \
  -p 127.0.0.1:<port>:<port> \
  -v __PROJEKT__-data:/data \
  ghcr.io/__OWNER_LC__/__PROJEKT__:<X.Y>
```

### B: Docker Compose

```yaml
services:
  __PROJEKT__:
    image: ghcr.io/__OWNER_LC__/__PROJEKT__:<X.Y>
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

<Build specifics in a few sentences.>

## Release from Forgejo (local projects)

<Remove this section if the project releases through GitHub (release.yml).>

`release-local.yml` releases a project that lives in Forgejo. It runs only on Forgejo and
only with the repository variable `LOCAL_RELEASE` = `true`; on GitHub and in every repo
without the variable all its jobs are skipped. A tag `v*` runs the full CI, builds
`linux/amd64` and `linux/arm64` in the runner's dind, pushes to
`dockerreg.services.shgnet:11001/<owner>/<repo>` (lowercase), signs each image and
attaches an SBOM attestation with the project's cosign key, verifies both with
`cosign.pub` and creates the Forgejo release with the SBOMs. A manual start is a dry
run without login, push or signature. Forgejo has no environment approval: the
protected tags `v*` (owner and `claude-code`) are the gate.

| Name | Kind | Purpose |
|---|---|---|
| `LOCAL_RELEASE` | variable | `true` turns the workflow on |
| `PUBLISH_FROM_FORGEJO` | variable | `true` also pushes and signs on Docker Hub |
| `REGISTRY_USER`, `REGISTRY_PASSWORD` | user secrets | login to the local registry |
| `COSIGN_PRIVATE_KEY`, `COSIGN_PASSWORD` | user secrets | cosign key pair of the owner |
| `DOCKERHUB_USERNAME`, `DOCKERHUB_TOKEN` | user secrets | Docker Hub, only with `PUBLISH_FROM_FORGEJO` |

All secrets are user secrets of the owner in Forgejo and hold for every repo; nothing
is set per repo. One cosign key pair serves all projects: `cosign.pub` in this
repository is its public key, `cosign.key` and its password are the user secrets and
are never committed. If `cosign.pub` is not a public key, the workflow stops before
anything is built. The signatures are not
in a transparency log, so verification skips the log check:

```sh
cosign verify --key cosign.pub --insecure-ignore-tlog=true dockerreg.services.shgnet:11001/<owner>/<repo>:<X.Y>
cosign verify-attestation --key cosign.pub --insecure-ignore-tlog=true --type spdxjson <image@platform digest>
```

## License

[<License name>](LICENSE) (`__SPDX__`). <What else it covers, e.g. images and documentation.>
