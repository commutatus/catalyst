# Security policy

## Supported versions

| Version | Supported |
| ------- | --------- |
| 11.x    | Bug fixes and security fixes |
| 10.x    | Security fixes only, for six months after 11.0.0 |
| < 10.0  | No |

Security fixes ship in a patch release of each supported line.

## Reporting a vulnerability

Do not report security vulnerabilities in public GitHub issues, discussions or pull requests.

Report them privately through [GitHub security advisories](https://github.com/commutatus/catalyst/security/advisories/new). Include:

- the affected version
- steps to reproduce, or a proof of concept
- the impact you expect, such as data exposure or privilege escalation

## What to expect

- We acknowledge a report within 3 business days.
- We confirm whether it is a vulnerability and share a fix plan within 10 business days.
- We coordinate the disclosure date with you, publish an advisory with the patch release, and credit you unless you ask us not to.

## Scope

In scope: the `better-platforms-catalyst` gem: its engine code, generators, JavaScript and mobile shell templates.

Out of scope: vulnerabilities in a host application's own code or configuration, and in third-party dependencies (report those upstream; we still want to hear if Catalyst uses one in an unsafe way).
