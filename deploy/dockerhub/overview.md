# <Product> <part>

[![CI](https://github.com/__OWNER__/__PROJEKT__/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/__OWNER__/__PROJEKT__/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/__OWNER__/__PROJEKT__)](https://github.com/__OWNER__/__PROJEKT__/releases)
[![License](https://img.shields.io/github/license/__OWNER__/__PROJEKT__)](https://github.com/__OWNER__/__PROJEKT__/blob/main/LICENSE)
![Platforms](https://img.shields.io/badge/platforms-amd64%20%7C%20arm64-blue)

![<Product> logo](https://raw.githubusercontent.com/__OWNER__/__PROJEKT__/main/assets/logo-light.svg)

__PROJEKT__ <part> – <what it does: the short description, at most 100 characters>.
<Rest of the paragraph: what the image does; with several images, a pointer to the other one.>

> **Status: pre-release.** Versions 0.x are not ready for production use.

<!-- security note of README.md -->

![<Detailed alt text of the architecture>](https://raw.githubusercontent.com/__OWNER__/__PROJEKT__/main/assets/architecture.svg)

## Tags

| Tag | Points to |
|---|---|
| `{version}` | exactly this release, never moves |
| `{series}` | the newest release of this series, with its fixes |
| `1.x` or `1` | the newest release of version 1 |
| `latest` | the newest release of all; it also moves to a new major version, so better use `1.x` |

Versions 0.x and release candidates have only their exact tag. Only the two newest version
series are checked for vulnerabilities, so use the newest release; the series before it gets
only fixes for high and critical ones.

<!-- quick start of README.md -->

<!-- important variables of README.md -->

The same images are on the GitHub Container Registry: `ghcr.io/__OWNER_LC__/__PROJEKT__`.

## Links

- [Source and known issues](https://github.com/__OWNER__/__PROJEKT__)
- [Documentation](https://github.com/__OWNER__/__PROJEKT__#readme)
- [Wiki](https://github.com/__OWNER__/__PROJEKT__/wiki)
- [Releases](https://github.com/__OWNER__/__PROJEKT__/releases)
