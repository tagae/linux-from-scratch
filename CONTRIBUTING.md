Contributing To This Project
============================

Fixes are welcome as pull requests against `main`, and problems as issues that name the profile, the
host and the step that failed. A new profile, a new package or a change to the framework starts as
an issue, with its design where it changes the framework
([Framework Changes](#framework-changes)).

Before a pull request, run:

```shell
make lint commit-lint    # shell code, recipes, profiles and commit messages (dash, shellcheck)
make invalidate          # drops the archives that the change makes stale
make <profile>-test      # for each profile that the change touches: build, boot, test
```

Through Docker, the last two are `make docker-invalidate` and `make docker-<profile>-test`. Commit
messages follow [docs/commit-messages.md](docs/commit-messages.md) (`fix: ...`), and
[Before Calling a Change Done](#before-calling-a-change-done) is the full checklist. The rest of
this file explains how the framework is put together, and its conventions.

Overview
--------

```text
lfs                                  CLI frontend
lib/                                 framework implementation; contains the lfs subcommands
platform/                            platform definitions
profile/                             the systems, with for each:
  <profile>.sh                         its recipe
  <profile>/files/                     the files of its system
  <profile>/test/                      its tests
  <profile>.md                         its documentation
package/                             package recipes
download/                            fetched artefacts
work/                                per profile (work/virt) and for the tools (work/tools):
  <key>/source/                        unpacked sources, next to the build directories
  <profile>/system/                    the system tree
  <profile>/sysroot/                   the sysroot of the cross toolchain
tools/<arch>/                        built tools and cross toolchain for each platform, for a
                                     build machine of the architecture <arch>
archive/                             package tarballs and SHA-256 digests
image/                               built disk images
bin/                                 project maintenance commands
check/                               quality assurance utilities
Makefile                             build rules
Dockerfile.{bootstrap,scratch,dev}   build and dev containers for reproducibility
```


Building the Toolchain
----------------------

### Bootstrap

This command builds, with the host's tools, a native toolchain and a set of temporary tools (bash,
coreutils, make, wget, meson, ninja...) into `tools/<arch>`, where `<arch>` is the build machine's
architecture, as `uname -m` names it:

```shell
./lfs tools bootstrap
```

### Scratch

This command builds, with the bootstrapped tools alone, the rest of the build machine's tools
(Python, Perl, CMake, kmod, btrfs-progs...) into the same directory, which can then build packages:

```shell
./lfs tools build
```

### Through Docker Compose

`make docker-tools` runs the same two commands in containers, which see the checkout at the path
that it has on the host (`PWD` in `docker-compose.yaml`), with volumes over `work/` and `tools/`.
Archives record the paths of their build, those of the build tools above all, so a build through
Docker Compose and one on a Linux host of the same architecture can use each other's. For the same
reason, a checkout that moves has to be built anew: `make invalidate` notices, as it records the
location with the commit, and drops the archives of the build machine's code, but `work/` and
`tools/` (or their volumes) have to go too.


Building the System
-------------------

This command builds the system of the profile into its system tree, `work/$LFS_PROFILE/system`:

```shell
./lfs system build
```

It first builds a cross toolchain for the profile's platform: `binutils`, a first `gcc`, the Linux
API headers and the C library, `glibc` or `musl`, then the full cross `gcc`. The profile asks for it
before it installs anything, with `lfs_system_toolchain glibc|musl`, which gives the system's C
library. Everything else comes from the profile, `profile/$LFS_PROFILE.sh` ([Profiles](#profiles)),
compiled with that toolchain: the kernel, the init (`systemd` or `busybox`) and the other packages.
Once the profile has run, the build copies the files of `profile/$LFS_PROFILE/files/` into the
system tree, and indexes the manual and Info pages of a system that ships them (`man=yes`,
`info=yes`, which the profile sets before its toolchain, as the C library has pages too).


Images
------

This command makes a disk image from the system tree, with its SBOM and its file manifests (see the
README, [Disk Images](README.md#disk-images)):

```shell
./lfs image build
```

Images observe the [Linux Filesystem Hierarchy Standard].


Emulating
---------

This command boots the built image, through an overlay that takes its writes:

```shell
./lfs qemu
```


Package Model
-------------

Each `package/<name>.sh` runs in a fresh subshell that predefines the hooks
`fetch`/`prepare`/`build`/`install`/`archive`/`unarchive` with sane defaults.

A package's name is the path of its recipe under `package/`, without the `.sh`. The Python libraries
live in `package/python/` and are named `python/<name>`, after their PyPI project without any
`python-` prefix, e.g. `lfs_system_install python/click`.

The directory of a package's name is its category (`python` for `python/click`, `.` for `bash`). The
framework puts everything of the package in the category's directory of `download/`,
`work/<key>/source/`, `work/<key>/` and `archive/<key>/`: its downloads and patches, its unpacked
sources, its build, stage and component directories, and its archives. Packages of different
categories therefore never share a path, so `python/foo` and `foo` can coexist. A category can have
helpers for its recipes in `lib/<category>.sh` (`lib/python.sh` for `python`), which the framework
loads for the recipes of that category alone.

A recipe downloads in `fetch`, and unpacks with `unpack`: `./lfs fetch` runs the `fetch` of every
recipe for the profile's platform with `unpack` doing nothing, and `make fetch` runs it for each
profile, so that CI downloads every source once, before any build. What a recipe downloads anywhere
else (the crates of `cryptography`, in `prepare`) is downloaded by each build.

A package may list other packages in `package_fetch_dependencies`, whose sources it needs to build.
The framework fetches them before building the package, and exposes their locations as
`<dependency>_source_dir` (`libgpg_error_source_dir` for `libgpg-error`).

`package_license` gives the package's licence as an [SPDX][SPDX License List] expression. A licence
that the list lacks is a `LicenseRef-<name>`, whose text, the source's own licence file verbatim, is
`package/<package>/LicenseRef-<name>.txt`, which the SBOM carries and `check/lint` looks for.

An archive's name ends with an architecture, that of the machine that runs what it holds: the build
machine's for a tool or a cross compiler (`bash-bootstrap-<version>.aarch64.tar.xz`), the platform's
for a package of a system (`bash-<version>.arm.tar.xz` for the Pi). It is the first part of `host`,
the target triplet, where that is set, and of the build machine's name where it is not.

A package's install can set its development files aside with `move_to_dev_component`, for its `dev`
component, which is installed only where wanted. The helper takes headers, static libraries,
pkg-config files and the like by itself, where the install has any, and deletes libtool's `.la`
files. A recipe names whatever else the component should hold as patterns of find(1)'s `-path`,
relative to the install directory (`usr/lib/cmake`) and quoted if they have wildcards. Each pattern
has to match, or the build fails, so a recipe names only what its install puts in place on every
build machine. It names what an option adds under the condition that sets the option (`docs_wanted`
in `libgpg-error.sh`), and pins what configure would otherwise take from the build machine (the
format and names of man pages, in `ncurses.sh`).

Programs and libraries are stripped as they are linked.


Conventions
-----------

All shell code should be POSIX compliant. In ash and dash, as in any POSIX shell, `A | B` does not
fail when `A` fails.

### External API

Shell variables are part of the **external API** if they parameterise `lfs`. They have uppercase
names, prefixed with `LFS_` so that none clashes with a variable of the caller's (e.g.,
`LFS_PROFILE`, `LFS_TIMEZONE`). They are the only variables of the caller's that `lfs` passes on to
builds, with `PATH`, `TMPDIR` and the working directory (`PWD`, `OLDPWD`), which keep their names:
`lfs` ignores every other variable.

After `tools bootstrap`, which builds the first tool set, `PATH` holds the tools' directories only:
nothing of the host's (a program, a config script, an interpreter) finds its way into a build.

### Internal API

Every other variable that functions use is part of the **internal API** (e.g., `package_version`,
`prefix`): it has a lowercase name, and is never exported.

### Encapsulation

A package recipe owns the functions it defines. Other recipes and profiles never call them, as that
would make a package depend on the implementation of another. Packages rely only on the framework
(`lib/`).

### Simplicity

The simplest codebase, with the fewest conditionals: a uniform rule beats a special-cased default.
Remove duplication where it appears, and prove that the result is unchanged.

### Comments

A comment says why the code is as it is now, in the present tense, briefly, in the density of the
surrounding code. It never tells how things were or will be: no "previously", "formerly", "no
longer", "used to", "still", "instead of", "fixed", no "kernels before 7.3 ...", no incident that
led to the code, and no history that a commit message carries. Where the code must differ between
the versions or platforms built today, a comment names the one that needs it ("the pi0's kernel
selects SYSCTL through PROC_SYSCTL"), not what came before or after. This holds for every comment
and every patch description.

### Framework Changes

A change to the framework (`lib/*.sh`, `Makefile`, `Dockerfile.*`, `docker-compose.yaml`, `lfs`)
starts from its design, shown before the change is made, unless the change is what was asked for.
The archive step only archives. Profiles are written on request, not speculatively.

### Versions and Commits

The project's versions follow SemVer, and a release is an annotated git tag `MAJOR.MINOR.PATCH`,
with no prefix, from the baseline `0.0.0`. `bin/version` prints the version of a tree: the tag's
when the tree is clean and on the commit of the most recent tag, and otherwise a pre-release of the
next version, named by `r`, for revision, and the abbreviated hash of the top commit, as short as
git finds it unambiguous (`0.2.0-rabc1234`), and ended by `-dirty` when the tree differs from its
commit. The `r` keeps valid a hash of digits alone that starts with 0, which SemVer does not allow
in a number. (Build metadata, `+hash`, would not do: SemVer ignores it when it compares versions.)
The next version is the tag's, raised by the summary lines of the commits since it: a `feat` after
`0.1.0` makes `0.2.0`, and a `fix` on top of it changes the hash, not the version. `bin/release`
tags the next version (`--dry-run` says which first), and `git push github X.Y.Z` publishes the tag.
The Makefile gives an image its release (`LFS_RELEASE`, the output of `bin/version`: in os-release's
`VERSION` and in the SBOM). No archive holds it, as every revision shares them.

Commit messages are semantic commits, `<type>: <subject>`, without scopes, as
[docs/commit-messages.md](docs/commit-messages.md) says, with the bump that each type makes. The
highest bump of the commits since the last tag applies, and sets the parts after it to 0. With only
commits that bump nothing since the last tag, `bin/version` shows a pre-release of the next patch (a
pre-release of the tag would sort before it), and `bin/release` has nothing to tag. Merges, fixups
and squashes bump nothing.

The interface is what users and profiles rely on: the make targets and their defaults, the `lfs`
commands and environment, the formats of `profile/`, `platform/` and the options of recipes, and the
layout of an image and of its SBOM. What an image holds is not the interface: upgrading a package,
whether or not that fixes a vulnerability, is an `upgrade`, which bumps the patch version.

`check/commit-messages` (`make commit-lint`, which CI runs) checks the messages since the last tag,
or all of them when there is none: the type and the subject of the summary line, its width, a blank
line after it and the width of the body. `git config core.hooksPath check/hooks` makes git refuse a
commit whose message fails it, and `git config commit.template docs/commit-template.txt` gives the
editor the template of a message.

### Documentation

Documentation never mentions an actual commit hash, which a rewrite of the history changes: it names
a release by its tag, a commit by its summary line and a state of the tree by its date. A made-up
hash, as in an example of a version, is fine.

### Markdown Conventions

* Prefer ASCII art.
  * In particular, prefer underlined headers over `#` and `##`.
  * Align table dividers so that they look fine in plain text.


Where Code Goes
---------------

* **One package's build**: `package/<name>.sh`, with `case $package_component`, and `default_*` for
  the rest.
* **Files shipped verbatim**: `package/<name>/<path as installed>`, copied by `install`.
* **What a system installs**: `profile/<profile>.sh` ([Profiles](#profiles)):
  `lfs_system_toolchain <libc>`, then flat `lfs_system_install X` (+ `lfs_sysroot_install X#dev` for
  build-time files), in dependency order, the options of a package at its call site, and the kernel,
  `( capabilities="<capability>..."; lfs_system_install linux )`, among the packages.
* **Helpers of one profile**: in its file, for its own use: no package uses them (see
  Encapsulation).
* **Helpers several recipes share**: `lib/<topic>.sh`, sourced in `lfs` (`lib/meson.sh`), or
  `lib/<category>.sh` for a package category ([Package Model](#package-model)). Recipe-facing names
  are plain (`meson_prepare`, `move_to_dev_component`), framework functions are `lfs_*`, and those
  that install a package are `lfs_<destination>_install` (`lfs_system_install`,
  `lfs_sysroot_install`, `lfs_tools_install`, `lfs_toolchain_install`).
* **Kernel options every system needs**: `package/linux/{base,<platform>,<arch>}.config`, each with
  its reason.
* **Kernel options that are optional**: `package/linux/<capability>.config`, each with its reason,
  named in the `capabilities` of the profiles that rely on it, with its part for an architecture,
  `package/linux/<capability>.<arch>.config`, or for a platform,
  `package/linux/<capability>.<platform>.config`.
* **Applets of BusyBox**: `package/busybox/<category>.config`, named in the `applets` of the
  profiles that rely on it: the category's applets that the kernels serve and a bare system has a
  use for, with their options and the category's reasons. `base.config` has the options that every
  system gets.
* **A change to an upstream source file** (a device tree included): a patch in `package/<name>/`,
  listed in the recipe's `package_patches`, which the framework applies before `prepare` and the
  SBOM names; a recipe never edits a source file with `sed` or `cat >>`. The Pi's device tree is
  `package/linux/<board>.patch`, which appends override nodes (later definitions win).
* **A profile's tests**: `profile/<profile>/test/<number>-<what>.exp`, Tcl scripts that `check/test`
  (`make <profile>-test`) runs in the order of their names, on one boot of the image, with the
  procedures that it and `check/console.tcl` define (its header has the conventions). Every profile
  has `01-boot.exp`, the first; a test is about one thing, starts and ends at the login prompt, and
  fails with `fail`, which says what was expected. The last powers the machine off.
* **A profile's documentation**: `profile/<profile>.md` gives an overview of the system and what to
  know before using it, and the system's manual page, where it has one, what is needed while using
  it. Neither repeats the other.
* **Static users and groups**: `package/<init>/etc/{passwd,group,shadow}` (`systemd`, `busybox`),
  shipped by the init, with root locked (`!`) and `/bin/sh`.
* **What gives a system its look and its policy, and what only it has** (issue, motd, the shell
  profile, the dotfiles of root and of the regular account (`home/$LFS_USER/`), the udev rules and
  systemd drop-ins that name its regular account or its devices, a script of its own with its
  units): `profile/<profile>/files/<path as installed>`, which the build copies after the profile's
  packages, with `$LFS_USER` (the regular account's name) replaced, in the path and in the contents,
  and nothing else. A path that a package installs is an error. Two profiles that want one file each
  have a copy of it, as profiles share nothing.
* **root's password and shell**: `( root_shell=/bin/bash; lfs_system_set_root )` in the profile,
  after the packages. root has no password unless `LFS_ROOT_PASSWORD` sets one, which belongs to the
  build, so no package ships it.
* **The regular account of a system**: `( user_shell=/bin/bash; lfs_system_add_user )` in the
  profile, after the packages. Its name is `LFS_USER`, and it has no password unless `LFS_PASSWORD`
  sets one; both belong to the build, so no package ships the account.

### Profiles

A profile is a whole system: the packages it holds, the init system and the kernel among them, as a
flat list in the order they are installed, with the options of each package at its call site. Its
name, `<platform>[-<name>]`, starts with the platform it runs on, and is the key of everything built
for it: `archive/<profile>/`, `work/<profile>/system`, `work/<profile>/sysroot`,
`work/<profile>/source` and the image.

A profile installs in a subshell, and installs its toolchain first, with
`lfs_system_toolchain glibc|musl`, whose C library is the system's: the library gives the ABI of the
target triplet (`aarch64-scratch-linux-musl`), which the platform's EABI follows (`eabihf`, for the
pi0). It sets no kernel option itself: it names in the `capabilities` option of the linux package
every capability it relies on, in alphabetical order, as capabilities do not build on each other.
Every profile installs the kernel, which `lfs` then copies, with the platform's device tree, to
`work/boot/<profile>`.

Profiles share nothing but the build tools: a package that two profiles install is built under each
one's key, and the profiles of one platform build their toolchains apart. Build-machine tools that a
system build needs (swig, the Rust seed, native Python modules) are installed into `LFS_TOOL_DIR`
from the profile with `lfs_tools_install <package>`, archived `*-tools-*` under the profile's key,
and never shipped. The tools that `lfs tools` builds are archived under the key `tools` instead, and
every system shares them, so their recipes use nothing of the platform (`target_arch`, `kernel_arch`
and the like are the platform's). A tool of a profile may: `rust` does. Its files in `LFS_TOOL_DIR`
are then the platform's, and two systems with such a tool cannot be built at once.


Writing Recipes
---------------

Read two recipes like yours before starting: copy idioms, not ideas.

* Use the upstream's own targets and options (`headers_install`, meson options, `make install`) over
  re-implementing them; add the missing tool rather than a workaround.
* Link dynamically; static only where dynamic complicates things (gcc's in-tree gmp, mpfr and mpc).
* A feature a recipe lets the caller switch (`gpgsm`, `libgomp`, `python`) is off unless the caller
  turns it on: the recipe says `: ${gpgsm:=no}`, and a profile or `lib/tools.sh` sets `=yes` for the
  features it uses and `=no` for none. Options that take a value or a place (`hashes`, `bindir`)
  have no such default, and neither has one that is no feature (`stripping`, `ssldirs`).
* No documentation: no man (unless `man=yes`), info (unless `info=yes`), doc, locale or NLS files;
  the install calls `move_to_docs_component`.
* No empty directories in a system, except mount points.
* Real hardware comes first: the Pi's boot partition is firmware, `config.txt`, `cmdline.txt` and a
  flat device tree blob.
* Pin everything: `package_source_hash=sha256:<hex>` of the tarball, checked against the upstream's
  digest or PyPI's JSON API; patches are kept in the repository.
* `package_license` is in SPDX for every recipe, from the real LICENSE files, bundled code included
  (Rust crates too).
* A file that another package installs is changed in that package's install (`system-files` is
  merged first, and the last file wins). A profile's files come last, and never replace one.
* Every program of a system has its interpreter in it: a script's shell (`/bin/sh` is `dash`, or
  `ash` where BusyBox is the userland, and a system that has `bash` for its users' sake has no
  script of its own that runs in it), an executable's dynamic linker (`ldd` is a bash script). Move
  such a program to the `dev` component, or leave it out.


systemd
-------

* No presets run. A unit is enabled as `systemctl enable` does it: the recipe makes the symlink
  under `/etc/systemd/system/<target>.wants/`, with an absolute target in `/usr/lib/systemd/system`;
  a symlink under `/usr/lib` reads as "disabled" to `is-enabled`. A profile ships regular files
  only, so it enables a unit with a drop-in that wants it
  (`profile/<profile>/files/etc/systemd/system/<target>.target.d/<unit>.conf`, with `Wants=`).
* The image bakes a machine ID (`lib/image.sh`): the first boot is ordinary, and a first-boot
  `preset-all` would only warn about generated units. Images are per build, not per card.
* D-Bus is there (`dbus`, started by its socket), and there is no PAM or logind. Without polkit
  (`virt`), only root changes anything through the bus (`poweroff`, `systemctl restart`); other
  users read (`systemctl status`), and systemd's own `poweroff` fails for them without a word. With
  it (`pi0-pgp`: `polkit`, which the bus starts as the static account `polkitd`), systemd asks it
  about every change, and the rules of the profile (`etc/polkit-1/rules.d`) say who may make which.
  Nobody authenticates, so the setuid helpers are left out.
* Passwd is static: services run as root unless the user exists in the static files
  (`package/systemd/etc`: `messagebus`, `polkitd`, `pcscd`), so a daemon that upstream runs as its
  own user gets an account there, and its recipe leaves out the `sysusers.d` file. Units are
  upstream's, with the sandboxes they ask for: systemd links libseccomp, and the kernel's `systemd`
  capability has the seccomp and the namespaces they need (`polkit.service`, `pcscd.service` run as
  shipped). Where a profile has a policy of its own, it is a drop-in of the unit, and one that the
  service's own settings (a runtime directory is chowned to its user, sockets in it with it) do not
  undo. Prefer socket activation (`--auto-exit`).
* The `sysctl.d` file `50-default.conf` is the project's, in place of upstream's
  (`package/systemd/usr/lib/sysctl.d`).
* A new service leaves `is-system-running` at `running`, `--failed` empty, and nothing new at
  warning level.


Kernel
------

The kernel is configured from `allnoconfig`, layers and capabilities. Write down every option relied
on, even the ones that default to y, and the parents that gate a menu (`USB_SUPPORT`, `NET`,
`NETWORK_FILESYSTEMS`, `NETDEVICES`: each bit once), each with its reason: the Pi's are in
`pi0.config`, `arm.config` and `usb.pi0.config`, virt's in `virt.config`. Find dependencies in the
Kconfig, which `tar --include` extracts from the tarball, and verify the resolved `.config`, never
the files of `package/linux/`.

An option is a module (`=m`) wherever it can be. Built in (`=y`), with the reason, is only what the
kernel needs before it can load modules from the root, as there is no initramfs, what its console
takes, and what it would never load by itself. A kernel without the `modules` capability has every
option built in.

The console shows errors and worse (`CONFIG_CONSOLE_LOGLEVEL_DEFAULT=4`, in `base.config`, which
says why). `dmesg` has every message; `loglevel=7` on the command line brings them back to the
console.

The capabilities:

| Capability       | Supports                                                     |
|------------------|--------------------------------------------------------------|
| `btrfs`          | BTRFS file systems, the root file system among them          |
| `console`        | The terminal layer that consoles build on                    |
| `devtmpfs`       | Device nodes in /dev, mounted before init starts             |
| `ext4`           | ext4 file systems, such as those of USB sticks and drives    |
| `fat`            | FAT file systems, such as the Pi's boot partition and sticks |
| `hardening`      | Kernel self-protection and CPU vulnerability mitigations     |
| `hidraw`         | HID devices on USB, such as security keys, as `/dev/hidraw*` |
| `modules`        | Loadable kernel modules, and their protection                |
| `overlay`        | Overlay file systems, such as memory over a read-only root   |
| `serial-console` | A UART as the kernel's console and early console             |
| `systemd`        | systemd requirements                                         |
| `usb`            | USB devices, also from user space through `/dev/bus/usb`     |
| `usb-storage`    | USB sticks, drives and card readers, with MBR and GPT tables |
| `zero-on-free`   | Zeroing of memory as it is freed, so secrets do not linger   |


Cross-Compiling
---------------

* pkg-config: `PKG_CONFIG_LIBDIR`, which replaces the path, never `PKG_CONFIG_PATH`. pkgconf
  prefixes the sysroot onto absolute-path `.pc` variables unless `PKG_CONFIG_FDO_SYSROOT_RULES=1`,
  which is needed where meson reads them as install directories (pcsc-lite, ccid).
* meson: `meson_prepare`, which empties the build directory and writes the cross file; pin what
  meson takes from the build machine (libdir, split-bin, uid ranges).
* CMake: `cmake_toolchain_file`, which writes the toolchain file of a cross build.
* autotools: `--host` and `--build`; cache values only for tests that cannot run. `*-config` scripts
  leak build paths (pass an absolute override, as `gnupg.sh` does with `GPGRT_CONFIG`); old
  configure tests break under C23 (`-std=gnu17` for gmp, gnupg, flex); libtool `.la` files in the
  sysroot misdirect later builds (`move_to_dev_component` deletes them, and a recipe that does not
  call it deletes its own); guard same-arch cross builds, where `build` equals `host`.
* Python (CPython 3.14, `python` and `dev` components): extensions and wheels are built by the
  `LFS_TOOL_DIR` Python against the target's sysconfigdata (`lib/python.sh`: `python_wheel` and
  `python_install_wheel` for a build backend, `python_install_modules` for pure Python,
  `python_site_packages`; templates `package/python/cffi.sh` and `package/python/pycparser.sh`).
  Recipes never mention `python_version`, which the framework sets. Bytecode is precompiled
  unchecked-hash so that the Pi never writes `__pycache__`; no pip, and no dist-info unless metadata
  is read at run time. The default `package_source_dir` is right unless the sdist's directory is
  spelled differently from the name (`more_itertools-...`): then the recipe sets it, with `python/`
  in it.
* Rust: the seed is in `LFS_TOOL_DIR` (`package/rust.sh`, `lfs_tools_install rust`); the triple is
  `$target_arch-unknown-$target_kernel-$target_abi`; crates are fetched at fetch time and built
  `--locked --offline`; `--remap-path-prefix` keeps build paths out of panics; binaries are
  stripped.
* ARMv6: no `-march` or `-mcpu` overrides from a build system's guesses (`readelf -A` shows no
  v7-only instructions); 32-bit atomics are inline, 64-bit ones go through libatomic (shipped by
  `gcc#runtime`).
* A file of a system that carries a build-machine path (an RPATH, debug sections, panic strings, the
  record that a package keeps of its build) is a defect, as is such a file of its sysroot, which
  holds the `dev` components too. The cross compilers name sources relative to the work directory
  (`-ffile-prefix-map`, built in), a configure that records the path it is run by gets a relative
  one (`ncurses.sh`), what a package records otherwise is rewritten (`python.sh`), and the system
  build fails where a file or a link of the system or the sysroot names the work or the tool
  directory. It does not look into compressed files.

### Platforms with the Build Machine's Own Triple

On virt and arm64, built on an aarch64 Mac, with glibc, the triple is `aarch64-unknown-linux-gnu`,
the build machine's, though the compiler is the cross `aarch64-scratch-linux-gnu-gcc`: tools that
compare triples see a native build. For `cryptography`:

* cargo has one linker setting per triple, shared by build scripts and proc-macros (which run on the
  build machine; `rust.sh`'s `cargo` wrapper points them at the tools' compiler) and by the
  platform's code. With equal triples the cross linker is silently replaced, and the extension links
  against the tools' glibc with its RPATH. The cross linker goes to the single compilation that
  links the platform's code: `cargo rustc ... --lib -- -C linker=$host-gcc`.
* The `cc` crate reads `CC_<triple_with_underscores>`, then `HOST_CC` if the triples are equal, else
  `TARGET_CC`, then `CC`: set `CC_<triple>` and `AR_<triple>`.
* pyo3 detects cross builds by comparing triples: set `PYO3_CROSS=1` with `PYO3_CROSS_LIB_DIR`.
* The `LFS_TOOL_DIR` Python and the platform's share a multiarch name: select the sysconfigdata by
  name and by path (`python_wheel` sets `_PYTHON_SYSCONFIGDATA_NAME` and `_PATH`).

A recipe is proven on a platform with a different triple (pi0) and on one with the same (virt):
check the extension's `readelf -d` (RPATH, NEEDED).


Before Calling a Change Done
----------------------------

1. The package's archive is deleted and the package rebuilt, and the build log shows the rebuild and
   no error.
2. No library is newly needed but unshipped; `readelf -A` is right; licences and hashes are
   verified.
3. The system boots in QEMU: the standard checks are clean, the profile's tests pass
   (`make <profile>-test`), and the change is exercised with emulated devices, by a test of the
   profile where it can be.
4. The real build command, run again, is a no-op.
5. Comments are timeless and nothing is duplicated; no test leftovers remain under `image/`, `work/`
   or the repository; the README is updated when user-visible behaviour changed.
6. The report names what was not verified (hardware, PINs, speed) and any framework change that it
   proposes.


Pointers
--------

* <https://www.raspberrypi.com/documentation/computers/processors.html>
* <http://www.dettus.net/detLFS/>
* <https://www.linux-magazine.com/Issues/2021/245/detLFS>
* <https://blog.jgosmann.de/posts/2021/02/07/a-guide-to-crosscompiling-applications/>


[Linux Filesystem Hierarchy Standard]: https://refspecs.linuxfoundation.org/FHS_3.0/fhs-3.0.html
[SPDX License List]: https://spdx.org/licenses/
