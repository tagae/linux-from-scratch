Security
========

Report a vulnerability in the framework, or in a system that it builds,
[privately](https://github.com/tagae/linux-from-scratch/security/advisories/new), not in a public
issue.

What the `pi0-trust` system protects, and what it does not, is in its page, under
[Privacy](../profile/pi0-trust.md#privacy).

Known vulnerabilities of upstream packages are found by scanning the bill of materials of each
image: `make vulnerability-check` runs the scan locally, and CI runs it after each build of `main`.
A package is upgraded once its upstream releases a fix.
