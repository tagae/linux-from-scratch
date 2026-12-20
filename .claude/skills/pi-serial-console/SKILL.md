---
name: pi-serial-console
description: Drive a real Pi running an image of this project over its USB serial console - run commands as root, the regular account or in the shell already logged in, answer passphrase prompts, tell which build the card holds, check the hardware. Use to check or debug a real Pi (pi0, pi0-trust); not for QEMU (qemu-image-testing).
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
* Run `loginctl list-sessions` and `tmux ls` first: sessions and tmux outlive their logout, and hold
  the user's work. Do not attach to them, and reboot only if the user says so.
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

The Zero is slow where QEMU does not show it: `ykman` takes 15 s to start, and
`cryptsetup luksFormat` or three GnuPG subkeys 40 s.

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
