# <Product> <part>

![Platforms](https://img.shields.io/badge/platforms-amd64%20%7C%20arm64-blue)

__PROJEKT__ <part> – <what it does: the short description, at most 100 characters>.
<Rest of the paragraph: what the image does; with several images, a pointer to the other one.>

> **Status: pre-release.** Versions 0.x are not ready for production use.

Image: `docker.io/__DOCKERHUB_NS__/__PROJEKT__`.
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

## Quick start

```sh
docker run -d --name __PROJEKT__ --restart unless-stopped \
  --read-only --cap-drop ALL --security-opt no-new-privileges \
  --memory <limit> --pids-limit <limit> \
  -p 127.0.0.1:<port>:<port> \
  -v __PROJEKT__-data:/data \
  docker.io/__DOCKERHUB_NS__/__PROJEKT__:{series}
```

## Signature

Signed with cosign (own key), with an entry in the public Sigstore transparency log (Rekor):
`cosign verify --key cosign.pub docker.io/__DOCKERHUB_NS__/__PROJEKT__:{version}`.

## License

__SPDX__
