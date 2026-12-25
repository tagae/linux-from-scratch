Linux From Scratch
==================

[![CI](https://github.com/tagae/linux-from-scratch/actions/workflows/ci.yaml/badge.svg)](https://github.com/tagae/linux-from-scratch/actions/workflows/ci.yaml)
[![Vulnerability scan](https://github.com/tagae/linux-from-scratch/actions/workflows/vulnerabilities.yaml/badge.svg)](https://github.com/tagae/linux-from-scratch/actions/workflows/vulnerabilities.yaml)

Build Linux systems from first principles.

Starting from your host's compiler, LFS builds a self-standing toolchain that can build any of the
Linux profiles defined in this project.

This approach to bootstrap a full Linux installation follows [Linux From Scratch] and
[Beyond Linux From Scratch], from which this project borrows the name.

The Linux system is defined by a *profile*. Three profiles come out of the box:

| Profile        | Runs on           | Purpose                          |
|----------------|-------------------|----------------------------------|
| [virt-systemd] | QEMU              | Minimal systemd on glibc         |
| [virt-busybox] | QEMU              | Minimal BusyBox on musl          |
| [pi0-trust]    | Raspberry Pi Zero | Air-gapped keys and certificates |

[virt-systemd]: profile/virt-systemd.md
[virt-busybox]: profile/virt-busybox.md
[pi0-trust]: profile/pi0-trust.md


Quick Start
-----------

Build the `virt-systemd` profile through Docker, boot the image on QEMU, and test the running host:

```shell
make docker-test
```

The first run compiles everything; later runs reuse the archives of the packages already built.
Besides Docker Compose, this takes QEMU 11.1 and `expect` 5.45.3, or later, on the host
([Requirements](#requirements)).

For more information, see each profile's documentation in [profile](./profile).


### How It Works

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
which comes prebuilt with the compiler and is linked into the Rust programs of the image: the
`cryptography` Python module and `vivid`.

[CONTRIBUTING.md](CONTRIBUTING.md) tells how the project is put together.


### Requirements

A Linux host needs:

* to build the tools (`make tools`): a C and C++ toolchain, the `curl`, `wget`, `rsync`, `gawk`,
  `bison`, `python3` and `patchelf` commands, and CA certificates;
* to build images (`make image`): a working `sudo`;
* to boot images in a VM (`make qemu`): QEMU 11.1 or later, with `qemu-img`, and for the `virt`
  profiles, access to `/dev/kvm`;
* to test them (`make test`): `expect` 5.45.3 or later;
* to sign images (`make sign`) and check their signatures (`make signature-check`): OpenSSH 8.2 or
  later, `jq`, `shasum` and `realpath`, and, to sign with a security key, an `ssh-keygen` with FIDO
  support or an agent that holds the key;
* to validate SBOMs (`make sbom-check`): `pyspdxtools`, of the [spdx-tools] Python package;
* to scan them for vulnerabilities (`make vulnerability-check`): [Grype], [OSV-Scanner], `jq` and
  `curl`;
* to version the project: Git 2.36 or later, as the scripts read `bin/gitconfig` in place of the
  user's Git configuration.

Through Docker (`make docker-test`), containers build the tools and the images: the host, Linux or
not, needs Docker Compose instead of the first two, and the others to boot, test, sign and version.
`make docker-clean` and `make docker-distclean` need [yq] too.


### Building

A profile, `profile/<profile>.sh`, is documented in `profile/<profile>.md`. It is named
`<platform>[-<name>]`, after the platform it runs on (`pi0-trust` runs on `pi0`), and its name is
the key of everything built for it: package archives, system tree, boot files and image.

| Target                     | Does                                                          |
|----------------------------|---------------------------------------------------------------|
| `make <profile>-system`    | Builds the tools and the system tree                          |
| `make image/<profile>.img` | The same, then makes the disk image                           |
| `make <profile>-test`      | The same, then boots the image in QEMU and runs its tests     |
| `make <profile>-qemu`      | Makes the image, then boots it on the terminal, to log in     |
| `make invalidate`          | Deletes the archives made stale by changes since its last run |

A package is compiled only if it has no archive: after changing a recipe, a profile or the
framework, run `make invalidate` before the build. Through Docker, the targets are
`docker-<profile>-system`, `docker-<profile>-image`, `docker-<profile>-test`,
`docker-<profile>-qemu` and `docker-invalidate`. `make system`, `make image`, `make qemu` and
`make test` act on the profile that `LFS_PROFILE` names. Systems of different profiles can be built
at once:

```shell
make -j docker-test docker-pi0-trust-test
```

The path of the checkout must have no spaces, and a checkout that moves has to be built anew:
`make invalidate` then says what to remove.

The settings are environment variables, which `make` also takes as arguments:

| Setting             | Default        | Gives                                                      |
|---------------------|----------------|------------------------------------------------------------|
| `LFS_PROFILE`       | `virt-systemd` | The system that `make test`, `make image`... act on        |
| `LFS_TIMEZONE`      | `UTC`          | The image's time zone, in a profile that installs `tzdata` |
| `LFS_KEYMAP`        | US             | The layout of a keyboard, in a profile that installs `kbd` |
| `LFS_USER`          | `$USER`        | The name of the regular account, in a profile that has one |
| `LFS_PASSWORD`      | none           | That account's password; with none, it logs in without one |
| `LFS_ROOT_PASSWORD` | none           | root's password; with none, root logs in without one       |
| `LFS_QEMU_EXTRA`    | none           | More arguments for QEMU, such as `-device usb-ccid`        |

```shell
LFS_ROOT_PASSWORD='a root password' LFS_PASSWORD='a password' \
    make image LFS_PROFILE=pi0-trust LFS_USER=alice
```

Give passwords before `make`, as above: in an argument, `make` takes a `$` for a variable, and the
password becomes another.

The clock of a system is in UTC, whatever its time zone, which only changes how time is shown. A
system with systemd never starts its clock earlier than the time its image was made.


### Tests

`make test` boots the image in QEMU, without changing it, and runs the tests of the profile,
`profile/<profile>/test/`. The tests log in with the accounts that the image was built with, so they
read the same variables (`LFS_USER`, `LFS_PASSWORD`, `LFS_ROOT_PASSWORD`). To run them without
building:

```shell
check/test pi0-trust
```

The numbers of tests after the profile run only those, between the boot and the power-off:
`check/test pi0-trust 24 25`.


### Disk Images

When QEMU boots an image, the writes go to an overlay, `image/<key>.qcow2`, so that the image stays
unmodified.

On a Linux host that builds without containers, the image step can also write a system to a block
device, once `make <profile>-system` has built it. This erases the device, so `LFS_ERASE` must name
it too. The time zone and the keyboard layout belong to the image, so they are given here:

```shell
sudo LFS_PROFILE=pi0-trust LFS_TIMEZONE=Europe/Brussels LFS_KEYMAP=dvorak \
    LFS_ERASE=/dev/sdb ./lfs image build /dev/sdb
```

#### File Manifests

Next to the image, `image/<key>.root.txt` lists the files of its root file system, and
`image/<key>.boot.txt` those of its boot partition, if there is one.

#### Software Bill of Materials

Each image comes with an [SPDX 2.3][SPDX] document, `image/<key>.spdx.json`, which gives the hash of
the image and describes each upstream package ([design](docs/sbom-design.md)).

The SPDX project's validator checks the document, and [Grype] and [OSV-Scanner] scan it for known
vulnerabilities:

```shell
make sbom-check            # validates every document under image/
make vulnerability-check   # scans them, as CI does (fetches vulnerability data and CVE records)
```

#### Signatures

A signature, `<sbom>.sig` next to an SBOM, vouches for that SBOM and, through the hash that the SBOM
gives, for its image ([design and limits](docs/sbom-design.md#signing)). The build signs nothing.
Once an image is made, sign it and check the signature:

```shell
make sign              # signs every SBOM under image/
make signature-check   # checks every SBOM under image/: its signature and its image
```

The signing key is the file that `LFS_SIGNING_KEY` names, or else the one that git's
`user.signingkey` names:

```shell
make sign LFS_SIGNING_KEY=<key-file>
```

The trusted keys are those of `check/allowed_signers`. To trust another signer, add a line to that
file in the [allowed signers](https://man.openbsd.org/ssh-keygen.1#ALLOWED_SIGNERS) format, with the
same principal and namespace restriction, and without the key's comment, which can hold personal
data:

```text
lfs-release namespaces="sbom@linux-from-scratch" <key-type> <base64-key>
```

To check an image from elsewhere, put it in one directory with its SBOM and the signature, their
names unchanged. Then run the `check/signature` of a checkout that you trust, never one that came
with the image, because the script trusts the keys of its own checkout.

```shell
<checkout>/check/signature <directory>/<name>.spdx.json
```


### Licence

The framework is under the [MIT licence](LICENSE). The patches in `package/`, and the files there
taken from an upstream project (such as one of systemd's settings files), are under that project's
licence. The images hold software under the licences that their bills of materials list.

[Beyond Linux From Scratch]: https://www.linuxfromscratch.org/blfs/view/stable-systemd/
[Grype]: https://github.com/anchore/grype
[Linux From Scratch]: https://www.linuxfromscratch.org/lfs/view/systemd/
[OSV-Scanner]: https://github.com/google/osv-scanner
[SPDX]: https://spdx.github.io/spdx-spec/v2.3/
[spdx-tools]: https://pypi.org/project/spdx-tools/
[yq]: https://github.com/mikefarah/yq
