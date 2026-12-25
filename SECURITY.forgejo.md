# Security policy

## Reporting a vulnerability
Please report vulnerabilities privately to <private contact, e.g. an e-mail address>.
Do not open a public issue, pull request or discussion for a vulnerability.

Please include the affected component and commit, how to reproduce it,
what an attacker gains, and a proposed fix if you have one.

This project is run in spare time, so there are no fixed response times.
You will get an answer, and credit if you wish.

## Supported versions
| Release | Vulnerabilities checked | Fixes |
|---|---|---|
| newest | every night | all |
| newest of the version series before | every night | high and critical ones |
| older | no | none: update to a newer release |

## Scope
<In scope: code in this repository, e.g. ... Out of scope: ...>

## Verifying images
Images in the local registry and on Docker Hub are signed with the owner's cosign key
(`cosign.pub` in this repository; cosign 3 or newer). In the local registry without a
transparency log (cosign 3.1.7 or newer):

    cosign verify --key cosign.pub --rekor-threshold=0 \
      dockerreg.services.shgnet:11001/__OWNER_LC__/__PROJEKT__:<version>

On Docker Hub with an entry in the public Sigstore transparency log (Rekor), checked by
default:

    cosign verify --key cosign.pub docker.io/__DOCKERHUB_NS__/__PROJEKT__:<version>
