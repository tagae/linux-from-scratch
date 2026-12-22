---
name: pi-serial-console
description: Drive a real Pi running an image of this project over its USB serial console - run commands as root, the regular account or in the shell already logged in, answer passphrase prompts, tell which build the card holds, check the hardware, send files, try a kernel without flashing. Use to check or debug a real Pi (pi0, pi0-trust); not for QEMU (qemu-image-testing).
---

Driving a real Pi over its serial console
=========================================

`pi-run` logs in on the console (115200 baud, a USB serial adapter), runs each argument as a line of
the shell, prints what each wrote, and logs out. It needs `tio` and `expect`, and its header has its
variables.

```sh
P=.claude/skills/pi-serial-console/scripts/pi-run
$P user 'cat /etc/os-release' 'systemctl is-system-running'
$P root 'dmesg --level=emerg,alert,crit,err,warn'
PASSPHRASE='throwaway passphrase 42-x' $P user 'openssl genpkey -algorithm ed25519 -aes256 -out /tmp/k'
```

The Pi is in use
----------------

* One program reads the port. Where the user's `tio` holds it, ask them to quit it (Ctrl-T q); never
  kill it.
* Run `loginctl list-sessions` and `ls /tmp/tmux-*` first: sessions and tmux outlive their logout,
  and hold the user's work. Do not attach to them, and reboot only if the user says so. (`tmux ls`
  leaves an empty `/tmp/tmux-UID` behind.)
* Never `poweroff` or `halt`: only the user can power the Pi on again.
* USB sticks and security keys hold the user's data: only read them, unless asked otherwise. Never
  type a PIN: wrong ones block a YubiKey.
* What the console shows reaches you: use keys and passphrases of your own, under `/tmp`, and remove
  them after.

Somebody is logged in
---------------------

`pi-run` then refuses to log in. Where the user asks you to work in their session, as to look into a
fault that shows there, `$P session 'gpg --card-status'` runs in their shell and leaves it logged
in. Do not type into it otherwise: tmux redraws what goes through a pane, which garbles long output,
and `clear` drops the pane's scrollback.

Which build the card holds
--------------------------

`cat /etc/os-release` names it, with `-dirty` for one with uncommitted changes. The tree and
`image/` may be newer than the card: compare a file with `sha256sum` on both sides before taking a
difference for a bug.

Lines that ask something
------------------------

* `PASSPHRASE` answers passphrase prompts and `[y/n]`, and nothing else: no PIN, and no
  `Type 'yes' in capital letters` (`cryptsetup -q`).
* GnuPG's agent questions a passphrase without a digit or a symbol, which goes unanswered.
* Leave the standard error of such a line on the console: `openssl ca` asks there, so a pipe hides
  the question.
* A GnuPG prompt gives up after 60 s.
* Give GnuPG a home of its own (`GNUPGHOME=/tmp/...`), and run `gpgconf --kill all` after.

A script of your own
--------------------

For what `pi-run` does not cover, source `check/console.tcl` in an expect script. There, set
`timeout`: `expect -timeout N {...}` takes the block for one pattern, and runs none of its actions.
`log_file` needs `-a` with `log_user 0`.

Checking the hardware
---------------------

[`pi0-real-boot.md`](../qemu-image-testing/reference/pi0-real-boot.md) tells what a healthy boot
shows. As root, `btrfs scrub start -B -r /` reads the root file system back from the card, verifying
its checksums and writing nothing to it.

The Zero is slow where QEMU does not show it: `ykman` takes 6 s to start, and
`cryptsetup luksFormat` or three GnuPG subkeys 40 s.

The clock
---------

The firmware leaves the core at 700 MHz after the boot, and a kernel without a frequency driver
never raises it: a program then takes 1.4 times as long, and the Zero's `cpufreq` directory is
missing from sysfs. With the driver, `ondemand` goes to 1000 MHz under load. Wait a second after a
login before reading the idle value:

```sh
f=/sys/devices/system/cpu/cpu0/cpufreq
cat $f/scaling_driver $f/scaling_cur_freq
(timeout 4 sh -c 'while :; do :; done' &); sleep 2; cat $f/scaling_cur_freq
```

The frequency drivers are modules, which udev loads last of all, about 12 s into the boot. Built
into the kernel they changed nothing: the userspace of the boot took 13.0 and 13.4 s with modules
and 13.3 s without, though the boot is CPU-bound (13.6 s of 14.5 s busy, 0.3 s of I/O wait).

The temperature of the SoC, in thousandths of a degree, is `/sys/class/thermal/thermal_zone0/temp`
(about 30 degrees idle, and a degree more after 20 s of full load); the kernel powers the system off
at 90. The firmware's under-voltage flag is `/sys/class/hwmon/hwmon0/in0_lcrit_alarm`, 1 when it was
raised, and has been 0 so far.

A kernel without high-resolution timers makes every request to the SD card take 10 ms, and every
sleep of a program: `python3 -c 'import time; print(time.clock_getres(time.CLOCK_MONOTONIC))'`
prints 1e-09 with them and 0.01 without.

Surveying the system
--------------------

`scripts/pi-survey [health|hardware|speed|security]...` runs these probes as root, 5 minutes for
all. What they tell:

* Health: no failed unit, `tainted` 0, and no warning but `check access for rdinit=/init failed`.
  The fifth number of `/sys/block/mmcblk0/stat` is the writes to the card: 0 for a system that keeps
  nothing on it. `reference/pi0-real-boot.md` of the QEMU skill has the numbers of a healthy Pi.
* Hardware: `lsmod` lists the newest module first, so it tells the order udev loaded them in. The
  hardware generator feeds the kernel's pool where `rng_quality` is not 0 and a `hwrng` thread runs.
* Speed: `systemd-analyze` and `blame` for the boot; `openssl speed`, `cryptsetup benchmark` and a
  LUKS file in `/tmp` (`cryptsetup luksFormat` then `open --test-passphrase`, whose error that the
  device is too small is no matter) time what a stick's passphrase costs, and `ykman` the slowest
  program there is.
* Security: the sysctls, the setuid files and the sockets of the system.
* The HDMI console is slow where its screen is large: `time dmesg > /dev/tty1` times 178 lines on
  the display's mode (3.8 ms a line at 640x480, which a display-less Zero falls back to). It leaves
  the login prompt scrolled away: `printf '\033[H\033[2J' > /dev/tty1` clears the screen.

Sending a file
--------------

`pi-send FILE /tmp/NAME`, next to `pi-run`, copies a file to the Pi as root, in chunks that the Pi
checks, and prints its SHA-256 from both sides: 8.4 KB/s, so 4.4 MB take 9 minutes (run it in the
background). It needs the login prompt, like `pi-run`, and room in the Pi's `/tmp` (memory, 219 MB).

Trying a kernel without flashing
--------------------------------

Where the user is away, a new kernel and its modules go next to the system that runs, and one reboot
tries them: any other reset or a power cycle boots the old system. A kernel that hangs without a
panic needs a power cycle, which only the user can do: tell them first. The Pi holds the user's work
in memory, and the reboot closes their open keys stick: run `loginctl list-sessions`, `tmux ls` and
`find /run/memory/*/upper -type f` first (names only), and leave `/mnt/keys` alone, which reading it
mounts.

1. On the host, one payload of the kernel, the device tree and the modules, with the digests of all:

   ```sh
   docker run --rm -v linux-from-scratch_work:/w:ro -v "$PWD/work/boot/pi0-trust":/b:ro \
       linux-from-scratch-dev sh -c 'set -e; mkdir /tmp/new; cd /tmp/new
       cp /b/kernel.img /b/bcm2835-rpi-zero.dtb .
       mkdir modules; cp -a /w/pi0-trust/system/usr/lib/modules/. modules
       find . -type f -exec sha256sum {} + | sort -k2 > /tmp/SHA256SUMS; mv /tmp/SHA256SUMS .
       tar --owner=0 --group=0 --numeric-owner -cf - . | xz -9e' > payload.tar.xz
   ```

2. Send it with `pi-send`, unpack it into `/tmp/new` on the Pi (`tar -xmf`: its clock is behind the
   host's, and tar warns about every file), and check it there:
   `(cd /tmp/new; sha256sum -c SHA256SUMS | grep -vc ': OK')` prints 0.

3. The modules go into a snapshot of the root subvolume, which the running root, mounted read-only,
   does not prevent: `mount -o rw,subvolid=5 /dev/mmcblk0p2 /run/top`, then
   `btrfs subvolume snapshot /run/top/root/1 /run/top/root/2`, then replace what is under
   `/run/top/root/2/usr/lib/modules` with `/tmp/new/modules` as root and compare the two, then
   `btrfs property set -ts /run/top/root/2 ro true`, `sync` and `umount /run/top`. Never change
   `root/1`.

4. On the boot partition (`mount -t vfat /dev/mmcblk0p1 /run/boot`) add these files, and change
   none: `kernel-new.img` and `new.dtb` from the payload; `cmdline-new.txt`, which is `cmdline.txt`
   with `subvol=root/1` as `subvol=root/2` and the word `panic=30` added at the end (the old system
   takes over after a panic); and `tryboot.txt`, which is `config.txt` with its `device_tree=` line
   as `device_tree=new.dtb` and the lines `kernel=kernel-new.img` and `cmdline=cmdline-new.txt`
   added. Take the `sha256sum` of the other files before, and check it after.

5. Record the console (`pi-log`, stopped before `pi-run` runs again), and run as root
   `systemd-run --on-active=8 systemctl reboot --reboot-argument="0 tryboot"`: the firmware reads
   `tryboot.txt` once. The login prompt returns in about 30 s, and `/proc/cmdline` says
   `subvol=root/2` if the new kernel runs. `os-release` still names the old build, as the userland
   is a copy of it.

To keep what the trial showed, flash the image: the card then also holds files that no image has
(the `cmp` of the README fails until then).

Following a boot
----------------

`scripts/pi-log FILE` records the console until it is stopped, through restarts. Run it in the
background, and stop it before `pi-run`, which needs the port. It only reads: to restart the Pi
under it, first run `systemd-run --on-active=8 systemctl reboot` with `pi-run`.

A restart with no message
-------------------------

A panic prints before anything restarts, so a restart without one points at the supply: the Zero
neither limits what a USB device draws nor notices low voltage. The firmware's reset status tells:

```sh
od -An -tx1 /proc/device-tree/chosen/bootloader/rsts
```

`00 00 10 00` is a power-on alone, so the power was lost. `00 00 10 20` also has the watchdog's bit,
which `reboot` sets.

The kernel's messages
---------------------

The console shows all of them during the boot, and emergencies only from the login prompt on:
`dmesg` has them all. To have `pi-log` record them after a boot too, first run
`systemd-run --on-active=8 dmesg -n 8` as root with `pi-run`: each new login prompt lowers the
level, so it has to be raised after `pi-run` has logged out.

`usbfs: usb_submit_urb returned -121` comes as GnuPG talks to a YubiKey, and is harmless.
