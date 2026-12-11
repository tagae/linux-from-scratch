Image Software Bill of Materials
================================

**Status:** implemented in `lib/sbom.sh`. The document names the upstream packages and the Rust
crates that they link, with the CPEs and purls that scanners match
([What Scanners Find](#what-scanners-find)), and the patches applied to their sources. It leaves out
suppliers ([Choices for Later](#choices-for-later)).

**Question:** how should each image get a Software Bill of Materials (SBOM), and can it be SPDX?

**Answer:** yes, SPDX fits this project with little new machinery:

* **Licences:** the recipes declare their licences as SPDX expressions (`package_license`).
* **Provenance:** every source is pinned by URL and SHA-256 (`package_source`,
  `package_source_hash`).
* **Identity:** the recipes name their upstream packages and versions, from which a CPE follows for
  most of them.


Format
------

**SPDX 2.3, JSON.** SPDX is an ISO standard (ISO/IEC 5962:2021, for 2.2.1). Version 2.3 is what
validators, scanners (Grype, Trivy) and Dependency-Track read. SPDX 3.0 (JSON-LD) models builds
better (build profile, provenance), but tools barely read it. The document maps onto 3.0 almost one
to one, so moving later is cheap.

CycloneDX would also work, but SPDX matches the licence expressions of the recipes, and licence
compliance is the other use of the SBOM here.


What an Image's SBOM Contains
-----------------------------

One document per image, `image/<profile>.spdx.json`, next to the image:

* **Document:** `documentNamespace` derived from the image's SHA-256; `created`, the time the image
  is made; `creators`, `Tool: lfs-<LFS_RELEASE>`.
* **Root package, the image:** its file name, `downloadLocation` `NONE` (it is published nowhere),
  `copyrightText` this project's own, the image's SHA-256, and `versionInfo` `LFS_RELEASE`, the
  version of this project's tree ([CONTRIBUTING.md](../CONTRIBUTING.md#versions-and-commits)). The
  document `DESCRIBES` it.
* **A package for each upstream package that the system installs** (`lfs_system_install`), once:
  `bash`, `glibc`, `linux`, `cryptography`... It has `name`, `versionInfo`, `packageFileName` (the
  source's file name), `checksums` (`package_source_hash`), `downloadLocation` (`package_source`),
  `licenseDeclared` and `licenseConcluded` (`package_license`), `description`, and `externalRefs`:
  purl and CPEs ([Identifiers](#identifiers)).
* **A package for each Rust crate** that one of those links, once: its name, version, the licence
  that it declares, and its URL and digest on crates.io. The recipe lists them as it builds
  (`cargo_list_crates`), from `cargo tree`, which leaves out the crates of build scripts, procedural
  macros and tests: `Cargo.lock` names those too, and a scanner would report what no program holds.
* **A package for each patch** applied to a source, which the recipe lists in `package_patches` and
  the framework applies: its file's name, path in this tree (`packageFileName`) and digest.
* **Relationships:** the image `CONTAINS` each package, a package has a `STATIC_LINK` to each of its
  crates, and each patch is `PATCH_APPLIED` to the package whose source it changes. Scanners do not
  read this: a vulnerability that a patch fixes is reported all the same.
* **Extracted licences:** the text of each `LicenseRef-*` (the Pi firmware's, the time zone
  database's), kept in the declaring package's files directory as `LicenseRef-<name>.txt`, as the
  source is not unpacked when the archive comes from a cache.

`licenseConcluded` repeats `licenseDeclared`: the recipes take `package_license` from the source's
own licence files, and no further audit stands behind the conclusion. `copyrightText` stays
`NOASSERTION` for the packages: the notices are in the sources, which the SBOM's writer does not
see, and nothing gathers them.

The document names packages, not the archives that the system build made of them: the archives are
published nowhere, so their digests would tell nobody anything, and scanners match the packages'
identities alone. A document that lists the sources alone, each with the CPE and purl of what was
built from it, gives every finding of one that lists the archives, whether the sources keep their
purpose (`SOURCE`) or not, and a few more for python and zlib, which Grype matches without a CPE as
well. A package that the system installs twice is named once. A package without a source, such as
`system-files`, holds this project's own files, which the image stands for. The `dev` component,
which a system doesn't get, stays out.

Beside the document, `image/<profile>.kernel-files` lists the files that the image's kernel was
built from, one path of the kernel's source tree per line. It is not in the image. The kernel's
recipe makes it, and the vulnerability scan reads it ([The Kernel](#the-kernel)).


Identifiers
-----------

Scanners find a package's vulnerabilities by an identifier that their databases know: the NVD's CPE,
for most packages, and a package URL of a language's ecosystem, for the Python libraries and the
crates.

* **CPE.** `part:vendor:product:version`, which the document completes into a CPE 2.3 name. By
  default, the product is the package's name, the version its own, and the vendor the owner of the
  source's project on GitHub or GitLab (`openssl`, `libusb`, `yubico`), or else the name of the site
  that serves the source (`gnu` for `ftp.gnu.org`, `gnupg`, `kernel`, `python`). That is the NVD's
  name of 22 of the 35 upstream packages of a pi0 system with every feature. A recipe whose package
  the NVD names otherwise sets `package_cpe` to its CPEs: the NVD's `<name>_project` vendors
  (systemd, libffi, procps-ng), other vendors (shadow is `debian`, pcsc-lite `muscle`), a source on
  another site (zlib's on its author's GitHub, ncurses' on a mirror), the kernel
  (`o:linux:linux_kernel`), or `none` where the NVD has nothing (the Pi's firmware, npth, the time
  zone database). Scanners compare the version of the package with the vulnerable ones, so the
  document gives a package the version of its first CPE: the Pi's kernel, whose version is a tag of
  its fork (`stable_20261127`), is the 6.18.65 that the tag holds.
* **PyPI.** A package whose source is on PyPI has the purl `pkg:pypi/<project>@<version>`, and the
  name of its PyPI project (`python-dateutil`, not `python/dateutil`), which scanners match against
  the advisories of Python's packages: they look a Python package up by its name. It has no CPE.
* **Cargo.** A crate has the purl `pkg:cargo/<name>@<version>`, and no CPE.
* **Others.** A purl of type `generic`, with the source's URL and digest, which identifies the
  package to people, and to no vulnerability database.


How It Is Produced
------------------

No existing generator understands these recipes, so the project writes the document itself.

1. **Record what goes in.** `lfs_system_install` records what each recipe says of its package. It is
   taken when the package is installed, because only then does the recipe see the variables it was
   built with (the package key, the Python version).
2. **Write the document.** `lib/sbom.sh` writes it, in plain shell, at the end of the image build,
   which knows the image's digest.
3. **Check, scan and sign it.** The SPDX project's validator checks it (`make sbom-check`), Grype
   and OSV-Scanner scan it (`make vulnerability-check`, and CI), and OpenSSH signs it once the image
   is made ([Signing](#signing)).


Signing
-------

The SBOM holds the image's digest, which tells that the two belong together, but nothing about where
they come from: whoever changes either can write an SBOM that matches. A signature of the SBOM,
`<sbom>.sig`, adds that a trusted key vouches for the SBOM and, through the digest, for the image. A
check does not say which key.

* **Signer.** OpenSSH (`ssh-keygen -Y sign` and `-Y verify`). The owner signs with the key that git
  is configured to sign with (`user.signingkey`), so there is no second key to keep: an
  `sk-ssh-ed25519` key on a YubiKey, which asks for a touch for each signature. Signatures of SBOMs
  have a namespace of their own, `sbom@linux-from-scratch`, so that a signature that the key makes
  for another use, such as a git commit, does not pass for one of an SBOM.
* **Trusted keys.** The public keys are committed, in `check/allowed_signers`. The scripts take
  them, like their code, from their own checkout, never from the current directory, which anyone may
  have filled. So whoever can change that checkout can change whom it trusts.
* **Names.** An SBOM passes only if its file name is that of the image that it describes
  (`virt-systemd.spdx.json` for `virt-systemd.img`), so that a success is about the image that the
  SBOM's name stands for.
* **A step of its own.** Neither the build nor CI signs. Signing in the image build would need the
  signer among the build tools, and a touch in the middle of a build that runs under sudo. The image
  build only deletes the signature of an SBOM that it replaces.

A signature leaves out the file manifests (`*.root.txt`, `*.boot.txt`) and the `*.kernel-files`,
which the vulnerability scan reads. Nor does it tell that an image is the latest: an older one, with
its SBOM and signature, passes too.

Other signers fit less well:

* **minisign:** a new dependency, and a second key, kept on disk behind a passphrase, with no
  support for security keys.
* **cosign:** a large binary to pin. Its keyless signing records the signer's identity in a public
  log, and with a YubiKey it needs a separate PIV key.
* **GitHub's artifact attestations:** they cover only the images that CI builds, which are not
  published, and leave those built locally unsigned.


What Scanners Find
------------------

The scanners were tried in November 2026 on the documents of pi0, with old versions that have known
vulnerabilities added, so that a scanner that finds nothing is told from one that matches nothing:

* **Grype** is the one that finds the packages' vulnerabilities from the document alone, given their
  CPEs, or the purls of the Python libraries and the crates.
* **OSV-Scanner** reads the purls of PyPI and Cargo alone, and no CPE. It has the advisories of
  RustSec, some of which Grype lacks, such as those of unmaintained crates, so the scan runs it
  beside Grype.
* **Trivy** finds nothing, and **`sbom-cve-check`** cannot read the document.
* **`cve-bin-tool`** matches by bare name, so most of its findings are false.

The binaries of an image give Grype nothing, as the tree has no package database.

On the current versions, Grype finds what an update fixes. The rest is to triage, as
`check/grype.yaml` does.

### The Kernel

Grype matches the kernel by the version ranges of the NVD, which compare mainline version numbers:
the long-term line may have the fix of a CVE that the range still gives it. Most findings of an
image are the kernel's. `check/kernel-vex`, whose header has the method, leaves out those that the
kernel's own CVE records show as fixed in its line, or as in files that its build did not read. What
is left is read by a person.


Choices for Later
-----------------

* **Suppliers.** NTIA's minimum elements also ask for each component's supplier. A
  `package_supplier` (e.g. `Organization: GNU Project`), or `NOASSERTION` until then.
* **Rust's standard library**, which comes with the compiler and is in every program that it builds,
  is not listed.
* **Reproducible builds.** `created` could then be `SOURCE_DATE_EPOCH`, and per-file SHA-256s of the
  tree (`hasFiles`) would let a device check its own files against the SBOM, at the cost of a much
  larger document.
* **Attestations.** Once images are published, GitHub's artifact attestations could also tell which
  workflow run built each of those that CI makes.
