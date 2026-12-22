---
name: lfs-build-iteration
description: Build, rebuild and verify systems of this LFS framework from the Mac (Docker via Colima) - profile keys, archives and volumes, which stale state to delete after changing a recipe, kernel capability or framework file, running long builds, inspecting images and volumes, proving a refactor changed nothing. Use before and during any change to package/*.sh, lib/*.sh, package/linux/*.config or a profile. Booting the result is qemu-image-testing; the conventions for writing the recipe are in CONTRIBUTING.md.
model: sonnet
---

Building and verifying in this repo
===================================

Paths are from the repo root; `B=.claude/skills/lfs-build-iteration/scripts`.

Keys, archives, volumes
-----------------------

* A system is a profile, `profile/<profile>.sh` (`virt-systemd`, `pi0-trust`): the whole flat list
  of its packages, in install order, with the options of each at its call site, the init (`systemd`,
  `dash`) and the kernel among them (`( capabilities="<capability>..."; lfs_system_install linux )`,
  capabilities being `package/linux/<capability>.config`, alphabetical). The profile's name starts
  with its platform (`pi0-trust` runs on `pi0`) and is the key of everything: `archive/<profile>/`,
  `work/<profile>/system`, `work/<profile>/sysroot`, `work/<profile>/source`, `work/boot/<profile>`,
  `image/<profile>.img`. There are no features, no `INIT`, no `FEATURES`: to add a package, add its
  lines to the profile. The files of the system itself (issue, motd, `/etc/profile`) are
  `profile/<profile>/files/<path as installed>`, copied after the profile's packages, and root's
  account is set by `lfs_system_set_root` (`LFS_ROOT_PASSWORD`): neither is in an archive, so
  changing them rebuilds no package.
* Build: `make docker-<profile>-image` (Linux hosts: `make image/<profile>.img`); also
  `make image LFS_PROFILE=pi0-trust`. Result: `image/<profile>.img` and
  `work/boot/<profile>/{kernel.img,*.dtb,cmdline.txt}` (`cmdline.txt` for the Pi layout, whose boot
  package makes it).
* Packages are archived once: `archive/<profile>/<name>-<version>[-component].<arch>.tar.xz` +
  `.sha256`, `<arch>` being that of the machine that runs what it holds (`aarch64` for the tools on
  the Mac, `arm` for the Pi's packages): the toolchain, the kernel and every package of the profile
  under one key, so profiles share no archive. The build tools (`<name>-bootstrap-<version>`,
  `<name>-tools-<version>`) are under the key `tools`, built once for every system; those a profile
  installs with `lfs_tools_install` stay under the profile's key, as `rust` depends on the platform.
* A build overwrites `image/<profile>.img`, and every build makes another (the machine ID is
  random): copy the image before a build while a card flashed from it is yet to be compared with it
  (`cmp`, README, Checking the Card).
* A recipe re-runs ONLY when its archive is missing. After editing a recipe, patch, kernel
  capability, installed file or framework file, run `make docker-invalidate` (Linux hosts:
  `make invalidate`) before the build: it deletes the archives that what changed since its last run
  makes stale, uncommitted edits included, and says why. Its first run, with no recorded state,
  deletes every archive. An edit of any `package/linux/*.config` deletes the kernel archives of
  EVERY profile, not of those that use the file. To prove a kernel change moved nothing, save the
  resolved `.config` from the `work` volume (`$B/kernel-config` shows single options), rebuild, and
  `diff`.
* `lfs system build` (run by every `make docker-*`) wipes `work/<key>/system` and rebuilds it from
  archives: even a no-op takes 3-4 minutes and ends by making the image anew, with its manifests and
  its SBOM (`image/<key>.spdx.json`, which `lib/sbom.sh` writes from `work/sbom/<key>`, the list of
  packages `lfs_system_install` recorded). The QEMU overlay `<key>.qcow2` follows the image.
  Validate the SBOM with `make sbom-check`.
* Builds of DIFFERENT profiles can run at once from ONE make
  (`make -j docker-test docker-pi0-trust-test`, no job limit: tools first, then the systems side by
  side; each build uses `-j$(nproc)`). They share the `tools` volume, the downloads and
  `archive/tools`; each profile has its own sources (`work/<profile>/source`), work, archives and
  image; the cross toolchains share a few files (`libcc1`, `bfd-plugins/libdep.so`, docs), rewritten
  when a build extracts its own. Two cross gcc compiles at once got
  `Killed signal terminated program cc1plus` in a 12 GiB VM, and need 24 GiB or more: the `default`
  VM has 16 GiB, so build one profile at a time there. NEVER run two builds of the same profile
  (they share and wipe one sysroot, `work/<profile>/sysroot`), nor two profiles that install a
  platform-dependent build tool (`rust`, for `pi0-trust`'s `cryptography`): they overwrite each
  other's files in `tools`. Builds started apart on a cold state both build the tools: run
  `make docker-tools` first. `build-image` refuses while any build runs: for several, use make.
  Check with `ps aux | grep -E '[m]ake docker|[d]ocker compose run'`. A tool is extracted into
  `tools` only when the digest recorded in `tools/<arch>/.installed/<archive name>` differs, so a
  build never rewrites what another runs; after deleting a tool's archive the rebuilt one is
  extracted again.
* `system-files` is merged BEFORE the other packages and the last file wins: a file a package
  installs cannot be overridden from `package/system-files`; change it in that package.
* An edit of `profile/<profile>.sh`, even one word of a `capabilities` line, drops EVERY archive of
  the profile (rule 3 of `make docker-invalidate`: the toolchain, Python and Rust among them), and
  the next build is a cold one. Make the kernel change first and the profile edit last, and expect
  that cost; `bin/invalidate` has no dry run.
* Sources (`work/<profile>/source`, `work/tools/source`) and `work/` build directories persist:
  meson reconfigures a configured directory with its OLD options and compilers (the meson recipes
  wipe theirs in `prepare`). CMake keeps the `CFLAGS` of its first configure in `CMakeCache.txt`:
  after a recipe changes them, delete the package's directory under `work/<profile>/`. A source
  whose `.patched-*` stamp does not match its patch file, or its recipe's `package_patches`, is
  unpacked afresh, and the package's build directories go with it.
* The kernel `.config` is regenerated from `allnoconfig` + layers and capabilities at every
  `prepare`; allnoconfig drops options that default to y (KUSER_HELPERS, COMPAT_32BIT_TIME, ...):
  set them, then confirm with `$B/kernel-config KEY OPTION...` (the resolved lines, from the
  volume).

Run a build
-----------

```sh
$B/build-image KEY LOGDIR   # background; prints "pid N log PATH"; refuses if a build is running
$B/wait-pid N               # "finished" or "still running", before the tool's 600 s limit; call again
$B/build-summary LOG        # make's exit status, "compiled" (0 = only archives used), first errors
```

Wait on the PID: `pgrep -f make` in a wait loop matches itself. `sleep N; other` in one Bash call is
blocked (use `until ...; do sleep 5; done`). The network is needed only for missing sources. Minutes
for a kernel plus a few packages; a cold system takes over half an hour.

Commit verified work without being asked, amending the topic's commit for a follow-up. Commits here
are unsigned. Push only when asked: a push to `github` needs a touch of the user's YubiKey.

Docker, Colima, the Mac shell
-----------------------------

* Builds run in the Colima `default` VM (18 CPUs, 16 GiB), the active docker context `colima`, which
  holds the project's volumes and images: plain `make docker-...` and `docker ...`, no profile of
  its own, no `DOCKER_CONTEXT` or `--context`. The user's other profile (`collibra`) is not for this
  project.
* The containers see the checkout at its host path, with the volumes `work` and `tools` over `work/`
  and `tools/`: archives record paths, so a checkout that moves needs `make docker-distclean` and no
  archives.
* Colima shares only `$HOME`: `docker run -v /tmp/x:/x` mounts an EMPTY directory. Keep files in the
  repo or pipe a script: `docker run --rm -i IMG sh -s -- args < script`.
* Volumes `<project>_{work,tools}` (and `home`, the dev user's, which only `make docker-pristine`
  removes); images `<project>-dev` (Debian: readelf, python3, dash; for inspecting; the `dev`
  service of docker-compose.yaml, which `docker compose build dev` builds once, from Dockerfile.dev)
  and `<project>-scratch` (only the tools). `<project>` is the checkout's directory, so a worktree
  has its own, and `$B/compose-project` prints it. Inspect read-only:
  `docker run --rm -v linux-from-scratch_work:/w:ro linux-from-scratch-dev ls /w/<key>`.
* The Bash tool's shell is zsh with `cp mv rm` aliased `-i` (`command rm`; `/bin/cp -c` for APFS
  clones, GNU cp has none), GNU coreutils first (`stat -c`, `sed -i` without `''`), bsdtar
  (`--include`, no `--wildcards`). The user's shell is fish.
* Read upstream sources without unpacking all:
  `tar -xzf download/X.tar.gz -C <new empty dir> --include '*/path'` (Kconfig, devicetree, meson
  options, units).

Check what a build produced
---------------------------

* `$B/missing-libs KEY`: needed-but-unshipped libraries and RPATHs outside /usr/lib. A clean tree
  prints nothing, bar the line that the header explains for musl. Dlopened libraries are invisible.
* `$B/dangling-links KEY`: symbolic links whose target is not in the tree (boot fills /proc, /run,
  /sys, /dev and /tmp, so those targets pass). A clean tree prints nothing.
* `readelf -A` (pi0: ARM v6KZ + VFP; `objdump -d | grep -E 'movw|movt|dmb|sdiv|ubfx'` must be
  empty), `readelf -d`.
* `$B/elf-hardening [-l] KEY`: how many programs and libraries lack position independence, RELRO,
  BIND_NOW, the stack protector and `_FORTIFY_SOURCE`, and with `-l` which. Run it after a change to
  the compile or link flags (`lib/system.sh`), as a recipe that sets its own flags drops them.
* Inside an image, nothing booted: the scratch container is not privileged, the dev container is. As
  root in dev,
  `losetup -r -f --show -o $((START * 512)) --sizelimit $((SIZE * 512)) image/<key>.img` with START
  and SIZE from `sfdisk -d` (the tools' `tools/aarch64/usr/sbin/sfdisk`: dev has none), then
  `mount -o ro`. A read-only mount of a shrunk btrfs reports 0 available: `df` in the booted system
  is the real figure.
* Boot: qemu-image-testing.

Prove a refactor changed nothing
--------------------------------

1. lib/*.sh: `git show HEAD:lib/x.sh > OLD`; `$B/env-trace OLD lib/x.sh 'lfs_tools_build'` runs both
   under bash and dash with `lfs_install_package` stubbed to print the variables that matter.
   IDENTICAL for both shells and every driver means the environment of every install is unchanged
   (archives exist, so a rebuild alone would not run it).
2. Generated text (cross file, unit): extract the old text from `git show`, produce the new, `cmp`.
3. Rebuild the affected packages: copy their archives away, delete them, `build-image`, then
   `python3 -I $B/archive-manifest.py A.tar.xz > m` for old and new and `diff` (paths, modes,
   content hashes, symlink targets).
4. Boot and the standard checks are as before. Say which of these ran.

Trim what a package installs
----------------------------

1. Rehearse the `rm` lines of `install()` before building: extract the old archive into an empty
   directory, run the lines on it with `dash` (`package_install_dir` and `prefix` set), and compare
   `find` with the new archive's `tar -tf` afterwards: they must list the same files. An orphan, as
   the page of a removed tool, shows up here.
2. Removing headers, libraries or `.pc` files: also delete the archives of the packages compiled
   against them, as `make docker-invalidate` keeps those, and a cached archive hides the breakage.
3. Build every profile that uses the recipe; run `missing-libs` and `dangling-links` (the removal of
   a directory leaves the links to it), then the boot baseline: a unit that needed a removed tool
   fails or goes missing there.

Traps
-----

* A build that "passes" while a recipe is stale: `make docker-invalidate` was not run after the
  change.
* A no-op build has no compile lines (`compiled: 0`).
* A failure that makes no sense (sed's gnulib-tests wanting `windows.h` because the `ioctl`
  configure test died with `Bus error` in `rm`) is first a COLLISION: rerun alone before debugging;
  look for `Bus error`, `Segmentation fault`, `core dumped` ahead of the first compiler error.
* virt (aarch64 on an aarch64 Mac) is a cross build between different triples that triple-comparing
  tools see as native (CONTRIBUTING.md): a recipe proven for pi0 is not proven for virt, nor the
  reverse. Build both.
* `work/boot/<key>/` is per key: trust only the key you built.
