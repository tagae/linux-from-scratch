Linux From Scratch
==================

[![CI](https://github.com/tagae/linux-from-scratch/actions/workflows/ci.yaml/badge.svg)](https://github.com/tagae/linux-from-scratch/actions/workflows/ci.yaml)
[![Vulnerability scan](https://github.com/tagae/linux-from-scratch/actions/workflows/vulnerabilities.yaml/badge.svg)](https://github.com/tagae/linux-from-scratch/actions/workflows/vulnerabilities.yaml)

Build Linux systems à la carte.

This project draws inspiration from [Linux From Scratch] and [Beyond Linux From Scratch].

Starting from your host's compiler, LFS builds a cross toolchain, then the kernel, the init system
and the programs for a Linux system of your design. The result is a disk image that boots on the
targeted platform, with an accompanying bill of materials in SPDX format.

A system is defined by a *profile*. Three are defined in this repo:

| Profile        | Runs on                   | What it is                       |
|----------------|---------------------------|----------------------------------|
| [virt]         | QEMU                      | systemd on glibc                 |
| [virt-busybox] | QEMU                      | BusyBox on musl                  |
| [pi0-pgp]      | Raspberry Pi Zero         | Air-gapped keys and certificates |

QEMU runs the `virt` profiles with the host's architecture, aarch64 or x86_64. `virt` is the
default.

[virt-busybox]: profile/virt-busybox.md
[virt]: profile/virt.md
[pi0-pgp]: profile/pi0-pgp.md
[Linux From Scratch]: https://www.linuxfromscratch.org/lfs/view/systemd/
[Beyond Linux From Scratch]: https://www.linuxfromscratch.org/blfs/view/stable-systemd/


Quick Start
-----------

On Linux or macOS, you need Docker Compose to build, and QEMU and `expect` to boot and test (see
[Requirements](#requirements)). Then run:

```shell
make docker-test
```

This builds the tools in containers, then the `virt` system and its image, boots the image in QEMU
and runs the profile's tests. The first run compiles everything; later runs reuse the archives of
the packages already built. `make docker-pi0-pgp-test` does the same for the Pi system, in QEMU's
emulation of the Zero, and [its page](profile/pi0-pgp.md#quick-start) tells how to write the image
to an SD card. On a Linux host that meets the requirements, `make test` builds without containers.


How It Works
------------

```text
host's compiler, or the container of Dockerfile.bootstrap
  │  lfs tools bootstrap    native toolchain, temporary tools
  ▼
the built tools alone: nothing of the host is on PATH any more
  │  lfs tools build        Python, Perl, CMake...            → tools/<arch>/
  │  lfs system build       cross toolchain                   → tools/<arch>/
  │                         each package of profile/<p>.sh    → archive/<p>/
  │                         unpacked into the system tree     → work/<p>/system
  │  lfs image build        disk image                        → image/<p>.img
  │                         bill of materials                 → image/<p>.spdx.json
  ▼
check/test <p>              boots the image in QEMU and runs its tests
```

A profile lists the packages of its system in the order they are installed, each with its options.
Three lines of `virt-busybox`:

```shell
lfs_system_toolchain musl
( capabilities="btrfs console devtmpfs hardening"; lfs_system_install linux )
lfs_system_set_root
```

* **Nothing of the host.** `lfs` restarts itself in an environment that holds only `PATH`, `TMPDIR`
  and a few variables of its own. After the bootstrap, `PATH` holds only the tools it built.
* **Pinned sources.** Every source that a build downloads has its hash in a recipe or in a lock
  file, and every patch is in the repository.
* **Kernels from nothing.** Each kernel starts from `allnoconfig`, and takes its options from the
  files of `package/linux/`, which say why.
* **Accounted for.** Each image comes with its [bill of materials](#software-bill-of-materials) and
  lists of its files. CI scans the bills for known vulnerabilities.
* **Tested by booting.** CI builds each profile on a Linux runner and through Docker Compose, boots
  each image in QEMU and runs the profile's tests.

This is not a distribution: there is no package manager and nothing updates in place, so a system
changes by being rebuilt. Localisation and native language support are not supported. Two parts of
the Pi's image are not built from source: Broadcom's boot firmware, and Rust's standard library,
which comes prebuilt with the compiler and is linked into the `cryptography` Python module.

[CONTRIBUTING.md](CONTRIBUTING.md) tells how the project is put together.


Requirements
------------

A Linux host needs:

* to build the tools (`make tools`): a C and C++ toolchain, the `curl`, `wget`, `rsync`, `gawk`,
  `bison`, `python3` and `patchelf` commands, and CA certificates;
* to build images (`make image`): a working `sudo`;
* to boot images in a VM (`make qemu`): QEMU 11.1 or later, with `qemu-img`;
* to test them (`make test`): `expect` 5.45.3 or later;
* to sign images (`make sign`) and check their signatures (`make signature-check`): OpenSSH 8.2 or
  later, `jq`, `shasum` and `realpath`, and, to sign with a security key, an `ssh-keygen` with FIDO
  support or an agent that holds the key;
* to version the project: Git 2.36 or later, as the scripts read `bin/gitconfig` in place of the
  user's Git configuration.

Through Docker (`make docker-test`), containers build the tools and the images: the host, Linux or
not, needs Docker Compose instead of the first two, and the others to boot, test, sign and version.


Building
--------

A profile, `profile/<profile>.sh`, is documented in `profile/<profile>.md`. It is named
`<platform>[-<name>]`, after the platform it runs on (`pi0-pgp` runs on `pi0`), and its name is the
key of everything built for it: package archives, system tree, boot files and image.

| Target                     | Does                                                          |
|----------------------------|---------------------------------------------------------------|
| `make <profile>-system`    | Builds the tools and the system tree                          |
| `make image/<profile>.img` | The same, then makes the disk image                           |
| `make <profile>-test`      | The same, then boots the image in QEMU and runs its tests     |
| `make <profile>-qemu`      | Makes the image, then boots it on the terminal, to log in     |
| `make invalidate`          | Deletes the archives made stale by changes since its last run |

A package is compiled only if it has no archive: after changing a recipe, a profile or the
framework, run `make invalidate` before the build. Through Docker, the targets are
`docker-<profile>-system`, `docker-image/<profile>.img`, `docker-<profile>-test` and
`docker-invalidate`; `./lfs qemu image/<profile>.img` then boots an image. `make system`,
`make image`, `make qemu` and `make test` act on the profile that `LFS_PROFILE` names. Systems of
different profiles can be built at once:

```shell
make -j docker-test docker-pi0-pgp-test
```

Archives are named after the architecture that their programs run on, and the build tools hold the
path of the checkout, which must have no spaces. The containers see the checkout at that same path,
so builds through Docker and on a Linux host of one architecture can share their archives. A
checkout that moves has to be built anew: `make invalidate` drops the archives that it makes
useless, and says to run `make distclean`, or `make docker-distclean` through Docker.

The settings are environment variables, which `make` also takes as arguments:

| Setting             | Default | Gives                                                      |
|---------------------|---------|------------------------------------------------------------|
| `LFS_PROFILE`       | `virt`  | The system that `make test`, `make image`... act on        |
| `LFS_TIMEZONE`      | `UTC`   | The image's time zone, in a profile that installs `tzdata` |
| `LFS_USER`          | `$USER` | The name of the regular account, in a profile that has one |
| `LFS_PASSWORD`      | none    | That account's password; with none, it logs in without one |
| `LFS_ROOT_PASSWORD` | none    | root's password; with none, root logs in without one       |
| `LFS_QEMU_EXTRA`    | none    | More arguments for QEMU, such as `-device usb-ccid`        |

```shell
make image LFS_PROFILE=pi0-pgp LFS_ROOT_PASSWORD='a root password' LFS_USER=alice LFS_PASSWORD='a password'
```

The clock of a system is in UTC, whatever its time zone, which only changes how time is shown. A
system with systemd never starts its clock earlier than the time its image was made.


Tests
-----

`make test` boots the image in QEMU and runs the tests of the profile on it: the files of
`profile/<profile>/test/`, in the order of their names (`01-boot.exp`, `02-console-quiet.exp`...).
The first boots the machine and the last powers it off; each in between logs in on the console,
checks one thing, and logs out. The suite stops at the first failure, and says which test failed,
why, and what the console showed last. The tests boot the image through a temporary overlay, so they
start from the image as built and leave it unchanged.

The tests log in with the accounts that the image was built with, so they read the same variables
(`LFS_USER`, `LFS_PASSWORD`, `LFS_ROOT_PASSWORD`).

```shell
check/test pi0-pgp        # the same as make pi0-pgp-test, without building
```


Disk Images
-----------

When QEMU boots an image, the writes go to an overlay, `image/<key>.qcow2`, so that the image stays
unmodified.

On a Linux host that builds without containers, the image step can also write a system to a block
device. This erases the device, so `LFS_ERASE` must name it too:

```shell
sudo LFS_PROFILE=pi0-pgp LFS_ERASE=/dev/sdb ./lfs image build /dev/sdb
```

### File Manifests

Next to the image, a plain text file lists every file of each of its file systems:
`image/<key>.root.txt` for the root file system, and `image/<key>.boot.txt` for the boot partition,
if there is one: one path per line, absolute from the file system's root, sorted by byte.

### Software Bill of Materials

Each image comes with an [SPDX 2.3][SPDX] document, `image/<key>.spdx.json`, which gives the hash of
the image and describes each upstream package ([design](docs/sbom-design.md)).

The SPDX project's validator checks the document, and [Grype](https://github.com/anchore/grype)
scans it for known vulnerabilities:

```shell
make sbom-check            # validates every document under image/ (fetches the validator from PyPI)
make vulnerability-check   # scans them with Grype, as CI does (fetches Grype, its data, CVE records)
```

### Signatures

A signature, `<sbom>.sig` next to an SBOM, vouches for that SBOM and, through the hash that the SBOM
gives, for its image ([design and limits](docs/sbom-design.md#signing)). The build signs nothing.
Once an image is made, sign it and check the signature:

```shell
make sign              # signs every SBOM under image/ (a security key asks for a touch for each)
make signature-check   # checks every SBOM under image/: its signature and its image
```

Both targets go by the SBOMs, so they skip an image without one, and they stop at the first failure.
To act on some SBOMs alone, give them as arguments to the scripts that the targets run, `bin/sign`
and `check/signature`.

Signing and checking require each image to be next to its SBOM and to match the hash in it, and the
SBOM to be named after the image as the image build names it: `<name>.spdx.json` for `<name>.img`
(or for an image `<name>`). So an image that is renamed after signing fails the check, even if its
SBOM is renamed to match.

The signing key is the file that `LFS_SIGNING_KEY` names, or else the file that git's
`user.signingkey` names: a private key, or a public key whose private half an agent holds.

```shell
make sign LFS_SIGNING_KEY=<key-file>
```

The trusted keys are those of `check/allowed_signers`, and signing keeps a signature only if one of
them made it. An SBOM has one signature, so a second signer's replaces the first. To trust another
signer, add a line to that file in the
[allowed signers](https://man.openbsd.org/ssh-keygen.1#ALLOWED_SIGNERS) format, with the same
principal and namespace restriction, and without the key's comment, which can hold personal data:

```text
lfs-release namespaces="sbom@linux-from-scratch" <key-type> <base64-key>
```

To check an image from elsewhere, put it in one directory with its SBOM and the signature, their
names unchanged. Then run the `check/signature` of a checkout that you trust, never one that came
with the image, because the script trusts the keys of its own checkout. A success names the image
that it verified.

```shell
<checkout>/check/signature <directory>/<name>.spdx.json
```


Licence
-------

The framework is under the [MIT licence](LICENSE). The patches in `package/`, and the files there
taken from an upstream project (such as one of systemd's settings files), are under that project's
licence. The images hold software under the licences that their bills of materials list.

[SPDX]: https://spdx.github.io/spdx-spec/v2.3/
