# <Product> <part>

![Platforms](https://img.shields.io/badge/platforms-amd64%20%7C%20arm64-blue)

__PROJEKT__ <part> – <what it does; this line is the short description, at most 100 characters>.
<Rest of the paragraph: what the image does; with several images, a pointer to the other one.>

> **Status: pre-release.** Versions 0.x are not ready for production use.

Image: `docker.io/__DOCKERHUB_NS__/__PROJEKT__`.
Tags: `1` (newest 1.x) and the exact version such as `{version}`. There is no `latest`.

## Quick start

```sh
docker run -d --name __PROJEKT__ --restart unless-stopped \
  --read-only --cap-drop ALL --security-opt no-new-privileges \
  --memory <limit> --pids-limit <limit> \
  -p 127.0.0.1:<port>:<port> \
  -v __PROJEKT__-data:/data \
  docker.io/__DOCKERHUB_NS__/__PROJEKT__:{version}
```

## Signature

Signed with cosign (own key), without a transparency log:
`cosign verify --key cosign.pub --insecure-ignore-tlog=true docker.io/__DOCKERHUB_NS__/__PROJEKT__:{version}`.

## License

__SPDX__
