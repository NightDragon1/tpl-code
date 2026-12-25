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

## Verifying releases
Every release carries `SHA256SUMS` and its signature `SHA256SUMS.sigstore.json`, made
with the owner's cosign key (`cosign.pub` in this repository; cosign 3.1.7 or newer) and no
transparency log:

    cosign verify-blob --key cosign.pub --rekor-threshold=0 \
      --bundle SHA256SUMS.sigstore.json SHA256SUMS
    sha256sum -c SHA256SUMS
