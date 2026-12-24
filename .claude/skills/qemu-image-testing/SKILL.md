---
name: qemu-image-testing
description: Boot-test a built image (pi0, virt) under QEMU - run guest commands, diff the boot's warnings against a baseline, emulate USB sticks and readers, pass a real YubiKey through, answer PIN prompts, screenshot the HDMI console, test the clock across boots. Use after any change that ends up in an image, and before burning a card or trusting a build. Not for the real Pi or for building (lfs-build-iteration).
model: sonnet
---

Testing images under QEMU
=========================

`qemu-check` spawns `./lfs qemu` (as `check/test` does), so each platform runs the command its
`platform/<platform>.sh` defines. Needs the built image (`make docker-<key>-image`), `expect` and
the platform's `qemu-system-*`. Paths are from the repo root;
`Q=.claude/skills/qemu-image-testing/scripts`.

Run
---

```sh
$Q/qemu-check [--print] KEY ["EXTRA QEMU ARGS" ["GUEST COMMAND"]]
$Q/qemu-check pi0-trust "-device usb-ccid" 'ykman list --readers'
```

Boots a COPY of `image/KEY.img`, logs in as root (no password, or `LFS_ROOT_PASSWORD`), runs ONE
guest line, powers off, prints only that line's output (on failure: the end of the console and its
path). `./lfs qemu` boots an image through a qcow2 overlay next to it (`x.img` through `x.qcow2`),
which keeps what the system writes until the image is made anew: the image itself is never written,
and the copy gives each check a fresh overlay. Env: `IMAGE_COPY=path` keeps a copy (and its overlay)
across calls, `EXPECT_SCRIPT=` runs your own script (see Your own script), `VERBOSE=1`, `TIMEOUT=s`
(400), `LFS_STATE_DIR=`. `--print` prints the quoted QEMU command for `image/KEY.qemu.img` (made,
with `image/KEY.qemu.qcow2`; delete both after): to see what a platform runs, or to hand the user a
command that needs root.

The console on a display
------------------------

`$Q/screenshot-display KEY OUTDIR [LINE...]` (pi0 images with a display console) types each line on
`tty1` as the regular account, or as root with `LOGIN_AS=root`, and saves a screenshot after each,
to read back: fonts, colors, what an editor or a pager draws. No key presses can be emulated, so a
keymap is checked by reading the kernel's keys (`KDGKBENT`, as test 46 of pi0-trust does).

* A font that has a character may draw it with another's glyph (Spleen's half lines are full ones):
  judge shapes on screen, or compare the glyphs.
* `setfont` repaints what is on screen from the old font's glyph positions, so non-ASCII text turns
  into other characters: print it again after switching.
* The kernel's console maps no character above U+FFFF, so no font shows an emoji there. systemd
  leaves emoji out where `TERM=linux`, which it is not inside `tmux`.

Kernel messages and crashes
---------------------------

`echo '<0>text' > /dev/kmsg` sends an emergency message, which every console shows.
`echo 2 > /proc/sys/vm/panic_on_oom; tail /dev/zero` panics the kernel, after up to a minute on pi0
(`WAIT=90`). Nothing answers afterwards, so a script ends at its timeout.

The project's tests
-------------------

`check/test PROFILE` (`make PROFILE-test`) runs `profile/PROFILE/test/*.exp`, in order, on one boot
of the image (README, Tests; the conventions are in the header of `check/test`, and the procedures
in `check/testing.tcl` and `check/console.tcl`). It boots through a link to the image, so it leaves
`image/` as it was. Run it after a change that ends up in an image, and add a test for what the
change does. The tests expect an image built with the default options: test 46 of pi0-trust fails on
one built with `LFS_KEYMAP`. The image in `image/` is the latest build's, the user's included;
`grep KEYMAP /etc/vconsole.conf` in the guest tells its keymap. `LFS_TEST_TIMEOUT` (120 s a phase)
for a slow machine. Never run it while a build saturates the host: guests stall for minutes, a getty
seems hung, QEMU dies in the middle of a command, and every one of those failures vanishes on an
idle machine.

`check/test PROFILE N...` runs the tests with those numbers, and the first and the last of the
profile. A test relies on what the earlier ones left, so a selection with gaps can fail for no fault
of the image (21 without 20 finds the stick still open).

* The whole suite of pi0-trust: two unbroken ranges, side by side, each in the background with its
  output in a file, as the second outlasts the Bash tool's 600 s:
  `check/test pi0-trust $(seq -w 02 15)` and `check/test pi0-trust $(seq 16 50)`, up to the last
  number before 99.
* One test, while you work on it: with those that it needs, such as `check/test pi0-trust 24 31 32`,
  as 31 uses the drive that 24 plugs in.

Build no image while the tests run, as they boot the one in `image/`. A QEMU that runs already keeps
its image through a build, which renames the new one into place.

A failure shows the console only. For a unit's log, add a line to the test for one run:
`login root`, then `run_ok {journalctl -b -u UNIT; false}`.

Probe as the account that will run the command: root has a drive's partition table read anew itself,
while the regular account relies on udev (`LOGIN_AS=user` for `qemu-check`).

Checks and baselines
--------------------

```sh
$Q/qemu-check KEY "" "$(cat $Q/check-boot.cmd)"   # state, failed units, dmesg and journal warnings
$Q/check-baseline [--save] KEY ["EXTRA ARGS"]      # the same, diffed against baselines/KEY.txt
```

"No warnings" means those two lists, not the console. A baseline is per profile and per extra args;
recorded: `pi0-trust` (with `-device usb-ccid`) and `virt-systemd`. Without one the run is printed:
judge it once by hand (real-Pi baseline: `reference/pi0-real-boot.md`), then `--save`. A new diff
line is new: look. Without util-linux's tools (`dmesg`), the check reads the kernel's warnings from
the journal.

Known noise. pi0 under QEMU: `initcall_blacklist requires CONFIG_KALLSYMS` (QEMU-only), two
`dwc2_check_params: Invalid parameter max_packet_count/max_transfer_size` (QEMU's registers;
unconfirmed on silicon) and `check access for rdinit=/init failed` (real). virt: none
(`highmem-mmio=off` in the platform's QEMU machine spares the
`pci-host-generic ... Memory resource size exceeds max for 32 bits` of the 512 GiB PCI window). An
attached stick adds `sd 0:0:0:0: Power-on or device reset occurred`.

Platforms
---------

| | pi0 | virt |
|---|---|---|
| QEMU machine | `raspi0`, TCG, ~30 s per check | the Mac's arch with HVF (KVM on Linux), ~10 s |
| Console, disk | `ttyAMA0`, `mmcblk0p2`, DTB | virtio `hvc0` on stdio shared with the monitor (Ctrl-A c), `vda1`, no DTB |
| USB | DWC2 behind a hub (`usb` capability) | `qemu-xhci`, which no profile's kernel drives |
| Tested | end to end | end to end |

Without a pty (an agent sandbox that refuses them: `The system has no more ptys` from `expect`, so
from `qemu-check`, `check-baseline` and `check/test` too), boot the `--print` command with stdin
from a pipe or FIFO and wait for markers (`login:`, `Password:`) in the output file instead; the
same `check-boot.cmd` then works, joined on one line with `;` before the last `echo`.

New profile: `--print`, a plain `qemu-check KEY`, then `check-baseline --save`. Reader names carry
the guest's bus path (`(1-0000:00:02.0-1)` virt, `(1-1.1)` pi0): do not match them literally. The
Zero has one USB data port, so real use needs a hub. The emulated reader is 08E6:4433 (in ccid's
Info.plist).

Also
----

* Missing libraries and RPATHs first: `missing-libs` (lfs-build-iteration).
* Clock across boots: nothing saves it. Every boot starts at the image's build time, the date of
  `/usr/lib/clock-epoch`, whatever was set before (`date -u` right after a boot shows it).
* pi0-trust's root is read-only (`ro` in its `cmdline.txt`, and a read-only subvolume): to change a
  file of the image for a probe, write it in `/etc`, `/home`, `/root`, `/var` or `/tmp` (memory,
  gone at the next boot), or rebuild the image.
* Probes in the same line: `ykman --version`, `python3 -c 'import cryptography'`,
  `gpg-connect-agent "scd getinfo reader_list" /bye` (after `mkdir -p -m700 /root/.gnupg`).

USB devices (extra args, every platform)
----------------------------------------

`-device usb-ccid` (reader, no card), `-device usb-kbd` (gives /dev/hidraw0), a stick:
`$Q/make-fat-stick image/stick/stick.img 128M` (MBR+FAT32; path under $HOME), then
`-drive if=none,id=stick,file=<copy>,format=raw -device usb-storage,drive=stick` (copy the stick
too; it is /dev/sda, /dev/sda1). There is no emulated smart card or U2F device.

While the guest runs, a script plugs sticks in and pulls them out with `plug_in ID IMAGE` and
`unplug ID` (Your own script), and a person with the monitor's commands that these give (Ctrl-A c on
the console). QEMU drops the drive with its device, so each plug adds both. The next stick takes the
name that the last one freed (/dev/sda), and udev gives it to the group a while later: name a stick
by its ID, `/dev/disk/by-id/usb-QEMU_QEMU_HARDDISK_<ID>-0:0`, and wait until it is writable.

Files or a program for a guest, without a build: a tar archive as the whole stick
(`tar -cf files.tar -C DIR .`, attached the same way), then in the guest, once /dev/sda is there,
`tar -xmf /dev/sda -C /tmp`. /tmp runs programs.

A real YubiKey (needs the user: give them the command)
------------------------------------------------------

macOS gives only root the key's interfaces, `sudo` asks the user's PIV PIN (tickets are per
terminal), and the key must not be the one used for sudo.

1. `$Q/usb-host-info 1050:` lists bus, address, port. Two keys share `1050:0406`: unplug one, or a
   key behind a hub has a longer port path.
2. Select by bus and PORT, never address (it changes after every run):
   `-device usb-host,hostbus=2,hostport=1.1`.
3. `$Q/qemu-check --print KEY "-device usb-host,hostbus=2,hostport=1.1"`; the user runs it under
   `sudo`.
4. In the guest, read-only commands only (no `ykman ... reset`, no keygen):
   `mkdir -p -m700 ~/.gnupg; gpg --card-status`, `fido2-token -I /dev/hidraw0`, `ykman info`.

Ignore 14 lines `libusb_kernel_driver_active: -5 [NOT_FOUND]` (QEMU probes 16 interface slots, the
key has 2). `libusb_detach_kernel_driver: -3 [ACCESS]` and `can't set config #1, error -32` mean not
root, not passed through. A real key behind pi0's dwc2 aborts QEMU (`!usb_packet_is_inflight`, a
dwc2 model bug) on the first transfer: `fido2-token -L` and `gpg --card-status` both trigger it. The
key can only be tried on the Pi: virt's `qemu-xhci` would carry it, but the `virt-systemd` profile
has none of the tools. In the Terminal panel a fresh fish tab swallows its first command (a 10 s
terminal-query wait); `set -Ua fish_features no-query-term` fixes it, and is the user's
configuration.

Regular user
------------

pi0-trust has an account, `LFS_USER` (the user that ran make), with no password unless
`LFS_PASSWORD` sets one: `examples/user-commands.exp` logs in as it and runs lines. A FAT or exFAT
stick (`$Q/make-fat-stick PATH`, any label) is on `/mnt/usb-storage`, which systemd mounts at the
first access of any user and unmounts after 10 s idle. The stick for the keys is LUKS, made and
opened as test 16 of the profile does it, and is on `/mnt/keys`. The emulated `usb-kbd` is no
security key, so its hidraw device stays root's: to see the rule at work as root, copy
`70-security-keys.rules` (`profile/pi0-trust/files/usr/lib/udev/rules.d/`) to `/etc/udev/rules.d`
with `1050` replaced by `0627`,
`udevadm control --reload; udevadm trigger --subsystem-match=hidraw --settle`. Type nothing until
the login has completed, `Password:` answered if the account has one (a login that times out is a
flake: run again).

Your own script
---------------

For more than one line in the guest: prompts, several sticks, two accounts. Source `boot.tcl` (boots
and logs in), run the script with `EXPECT_SCRIPT=`, and print `QEMU_CHECK_BEGIN` and
`QEMU_CHECK_END` around the output to show. It has the procedures of the tests (`check/testing.tcl`,
`check/console.tcl`), so a probe that proves something becomes a test of the profile as it is:

| Procedure                               | Does                                                    |
|-----------------------------------------|---------------------------------------------------------|
| `run LINE`, `run_ok LINE [STATUS]`      | run a line; `run_ok` fails on another exit status       |
| `expect_refused LINE PATTERN WHAT`      | fails unless the line fails, saying the pattern         |
| `wait_for CONDITION [SECONDS]`          | waits until a command succeeds                          |
| `run_unlocking LINE`                    | answers cryptsetup and systemd with `$passphrase`       |
| `blank_disk NAME MIB`                   | makes a disk image, which goes as the script exits      |
| `plug_in ID IMAGE`, `unplug ID`         | a USB stick in the running machine                      |
| `monitor COMMAND`                       | a command of QEMU's monitor                             |
| `login root`, `login user`, `logout`    | change accounts                                         |

Examples, in the skill's `examples/`, beside `scripts/`: `examples/usb-sticks.exp` (an encrypted
stick, and a second one that comes and goes) and `examples/pinentry-import.exp` (`pinentry-tty`,
which asks on the console). Agents never type real PINs, only those of test keys.

To test a change of a unit or of a file of `/etc` without a build, write it to `/etc` as root (a
unit to `/etc/systemd/system`, then `systemctl daemon-reload`) and go on as the regular account.

Traps
-----

* "Failed to get write lock": an earlier QEMU still holds the overlay or stick.
  `ps aux | grep '[q]emu-system'`, then `pkill -f 'qemu-system.*<copy>'` (SIGTERM, throwaway copies
  only: `-9` corrupted a btrfs once).
* Login: wait for the glob `login:`, send `root`; root has no password, unless the image was built
  with `LFS_ROOT_PASSWORD`, which then answers `Password:`; skipping that hangs silently. Never wait
  twice for one marker.
* Keep a single check in the FOREGROUND with `TIMEOUT` below the tool's 600 s, so failures print:
  backgrounded expect hung QEMU repeatedly. Builds are the long things; those go in the background.
  Redirect to files, not `| tail`.
* A script that waits has to go on reading the console (`expect -timeout`, never `after`): unread,
  it fills up, and the guest stalls once the kernel prints much.
* `cp`, `mv` and `rm` ask before they overwrite, in the Bash tool's shell: without `command`, a
  script waits for the answer until the tool's limit.
* A message missing from a screenshot proves nothing alone: check on serial that the event happened,
  and take the same steps on the unchanged image.
* Tcl evaluates `$` and `[` in double-quoted `send` strings: type a guest `$(...)` as `\$(...)`.
  Guest markers come from the guest, typed from split strings (`QEMU_CHECK''_END`), never matched
  against `send`'s echo. `log_user 0` also empties `log_file`.
* Strip console escapes (`sed 's/\x1b\[[0-9;?]*[a-zA-Z]//g'`); never mirror raw console output to a
  live terminal: it answers the console's queries into the guest.
* Deriving a script from a working one by text replacement: ASSERT it matched (`python3 -I`,
  `assert old in s`). `sed -i ''` on the GNU sed here and non-matching regexes are silent no-ops
  (they gave a vacuous pass).
* After changing a recipe, delete its archive and rebuild, or you boot the old package.
* `qemu-check` types ONE line and appends `; echo QEMU_CHECK_END` to it: a probe kept in a file and
  joined with `;` must not end in one, or `;;` is a syntax error and the line never runs ("the
  command did not run", with the shutdown as the end of the console).
* `findmnt -n -t TYPE` exits 0 with no output when nothing matches: test its output, as
  `[ -z "$(findmnt -n -t ext4)" ]`, or count lines of `/proc/self/mountinfo`. The root is btrfs, so
  `-t btrfs` always lists it.
* `./lfs qemu` has no dry run: `qemu-check --print` prints its command.

What QEMU cannot tell
---------------------

The real firmware's answer to the USB power-domain request and the framebuffer it sets up (mode,
overscan, a display plugged in late), a USB keyboard's key presses (pi0's dwc2 model refuses the
transfers or hangs), OTG adapter and ID-pin host mode, current draw, SD speed, whether DMA and the
caches agree, real timing (TCG is not an ARM1176; an accelerated guest is not a slow board), and
every PIN or touch path. Say which of these a result leaves open.
