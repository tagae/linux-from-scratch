What a real Pi Zero boot looks like (Pi Zero Rev 1.3, kernel 6.18.34-pi0, 32 GB card, serial console)
=====================================================================================================

Measured on hardware on 2026-10-12, then updated for the later image changes. Use it to judge a QEMU
run and the user's first real boot. The `pi-serial-console` skill drives a real Pi.

The serial console shows the firmware's log (`uart_2ndstage=1` in `config.txt`) and then every
message of the kernel (`loglevel=8` in `platform/pi0.sh`), on `pi0-trust` until the login prompt.
The timings below are the kernel's own, from `dmesg`.

A healthy boot
--------------

From `reboot`: shutdown done +4.1-4.6 s, kernel starts +6.5-7.0 s, `init` +8.0-8.5 s, serial getty
+20 s, login prompt +22-23 s. `systemd-analyze`: 1.1 s kernel + 13.0 s userspace; the slowest units
wait for udev (`dev-mmcblk0p2.device` 11.9 s, `systemd-udev-trigger` 3.4 s). After login:
`is-system-running` = `running`, `--failed` empty, `/proc/sys/kernel/tainted` 0, no `oe:` in
`/proc/tty/driver/ttyAMA`, ~435 MB RAM with 23 MB used, 46 tasks, services only `init`,
`systemd-journald`, `systemd-udevd`, `serial-getty`. The card runs at 50 MHz, 4-bit, SD high speed
(`/sys/kernel/debug/mmc0/ios`); btrfs error counters (`/sys/fs/btrfs/*/devinfo/1/error_stats/*`) are
0.

Speed
-----

Measured on 2026-12-21 and -22 (`pi-survey speed` of the `pi-serial-console` skill), at 1000 MHz
under load and 28-31 C: userspace of the boot 13.0-13.4 s (CPU-bound: 13.6 s busy of 14.5 s);
`ykman --version` 5.9 s and `python3 -c pass` 0.4 s; RSA-2048 signs in 54 ms, Ed25519 in 1 ms;
SHA-256 runs at 30 MB/s and AES-256-CBC at 17 MB/s (OpenSSL's assembler); the kernel's Adiantum at
22 MiB/s, AES-XTS at 10.8; opening the stick for the keys (Argon2id, 128 MiB, 4 passes) takes 13.6
s, QEMU's 5 s; a scrub of the 177 MiB root takes 10 s. Under QEMU, none of it counts.

Messages that are expected
--------------------------

* From the firmware: `gpioman: ... pin ... not defined`, and without a display,
  `EDID error reading`.
* `OF: reserved mem: node linux,cma compatible matching fail`: the vendor devicetree's CMA node.
* `check access for rdinit=/init failed: -2, ignoring`: no initramfs.
* `tmp.mount: x-systemd.graceful-option=usrquota ... suppressing`; `Kernel Trace File System`,
  `Huge Pages File System` and `configfs` skipped.
* With USB: `dwc2 ...: dwc2_check_params: Invalid parameter max_packet_count=511` and
  `max_transfer_size=65535` (seen under QEMU, unconfirmed on silicon),
  `sd 0:0:0:0: Power-on or device reset occurred` when a stick is plugged in, and at info level
  `PM: genpd: Disabling unused power domains` and
  `raspberrypi-power ...: sync_state() pending due to ...v3d/hdmi/vec` (nothing uses those domains).
* `watchdog: watchdog0: watchdog left running` at shutdown: systemd-shutdown arms a 10 minute
  hardware watchdog on purpose.
* `systemctl list-units --all` marks not-found units with a dot (`auditd`, `display-manager`,
  `plymouth-*`, ...): dangling references, not failures; use `systemctl --failed`.
* QEMU only: `initcall_blacklist requires CONFIG_KALLSYMS`.

Absent by design (not faults)
-----------------------------

No logind and no polkit in virt-systemd: only root changes anything through D-Bus. pi0-trust has
both: its rule lets the regular account `poweroff`, `reboot` and `halt` (logind's actions) and
refuses it the rest (`systemctl restart` fails with `Access denied`), and a console login is a
logind session of the class `user-light`, so no `systemd --user` runs. `systemctl status` works. No
`/etc/hostname` (the name is `localhost`). The clock has no source and nothing saves it: every boot
starts at the image's build time (`/usr/lib/clock-epoch`); real times need `date -u -s`. The machine
ID is made with the image and persists. `file` and `ip` are not installed.

A health-check pass (one line each in the guest; `qemu-check` runs them under QEMU too)
---------------------------------------------------------------------------------------

```sh
systemctl is-system-running; systemctl --no-pager --failed; systemd-analyze
systemd-analyze blame --no-pager | head; systemd-analyze critical-chain --no-pager
dmesg --level=emerg,alert,crit,err,warn; cat /proc/sys/kernel/tainted
journalctl -b --no-pager -p warning | cut -c1-200
cat /proc/interrupts /proc/partitions; free -m; df -h; mount; cat /proc/tty/driver/ttyAMA | tail -1
cd /root && dd if=/dev/urandom of=t.bin bs=1M count=8 conv=fsync 2>&1 | tail -1
sha256sum t.bin > t.sum; sync; echo 3 > /proc/sys/vm/drop_caches; sha256sum -c t.sum
rm -f t.bin t.sum
```

On hardware, then reboot, and check that the machine ID is unchanged and the boot ID differs.
