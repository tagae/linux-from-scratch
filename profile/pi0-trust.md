Air-gapped Privacy System for Raspberry Pi Zero
===============================================

A Raspberry Pi Zero Linux for private, sensitive work, on a computer that is on no network and keeps
nothing of what is done on it. Its uses:

* making OpenPGP keys, keeping them on an encrypted USB stick and on paper, and moving their subkeys
  to a YubiKey, which `ykman` also manages;
* running certificate authorities, with their keys on encrypted USB sticks and in a YubiKey, for
  X.509 and SSH certificates;
* partitioning USB sticks and drives, making and checking FAT, exFAT, ext4 and BTRFS file systems on
  them, moving files between them, and copying them whole.

Its manual pages, which `man` shows on the Pi, tell how to use it:

* [`pi0-trust(7)`](pi0-trust/files/usr/share/man/man7/pi0-trust.7): the system, USB sticks and
  drives, and powering off;
* [`pi0-pgp(7)`](pi0-trust/files/usr/share/man/man7/pi0-pgp.7): OpenPGP keys and YubiKeys, with
  GnuPG;
* [`pi0-ca(7)`](pi0-trust/files/usr/share/man/man7/pi0-ca.7): certificate authorities, with OpenSSL
  for X.509 certificates and OpenSSH for SSH ones.


Privacy
-------

The system is meant to keep secret keys, their passphrases and the YubiKey's PINs from malware on
the networked computers that it exchanges files with. A certificate authority signs what such
computers ask it to: read each request before you sign it.

* The system is on no network: its kernel has no TCP/IP, no network devices, no Wi-Fi and no
  Bluetooth, and the Zero (unlike the Zero W) has no radio. What goes in or out goes over USB, the
  serial console or HDMI.
* It keeps nothing: the SD card is not written while the system runs, memory never swaps and is
  zeroed as it is freed, and powering off forgets what was done.
* The steps that make keys draw on two random generators, the Pi's and the YubiKey's, either of
  which would make them unpredictable.

It does not encrypt the SD card, nor check at boot that the card holds what was written to it
([Checking the Card](#checking-the-card)). Its kernel reads what is plugged into it: a device or a
file system made to attack it can exploit a flaw in that code, and a device that poses as a keyboard
can type on the console.

The USB stick for the keys is encrypted as a whole (LUKS), and opens with a passphrase, or with a
YubiKey enrolled for it and its PIN. If both are lost, so is what it holds. The regular account
makes it, and opens and closes it with `doas`.

It holds secret keys encrypted with passphrases of their own, which are hashed to slow down
guessing: as many times as OpenPGP can encode for OpenPGP keys, and with scrypt (X.509) or bcrypt
(SSH) for the keys of certificate authorities. Whoever gets the stick and its passphrase or YubiKey
has to guess those passphrases too: choose long ones. A copy of an OpenPGP key on paper is protected
by the same passphrase. The stick also hides the rest of what it holds: public keys, revocation
certificates and the records of certificate authorities.

Beyond its reach are attacks on the hardware, such as probing or freezing the memory, or measuring
its power and radiation; Broadcom's boot firmware, which nothing on the Pi Zero can check; and a
compromised computer that builds the image, which therefore has to be trusted.


What You Need
-------------

* A Raspberry Pi Zero and an SD card.
* A console, either of these:
  * An HDMI display and a USB keyboard, which keep all that is typed and shown on the Pi. The Zero's
    HDMI port is a mini one. Connect the display before powering on. The display shows the kernel's
    messages as the Pi starts, then the login prompt.
  * A computer with a USB to TTL serial adapter. That computer is inside the air gap: it sees all
    that is typed there, passphrases and PINs included, and all that the Pi prints there, and it can
    type into a session. Trust it as much as the Pi: use one that is on no network, or booted from a
    live system with its networking off.
* To plug several USB devices into the Zero's one data port, an OTG adapter and a USB hub. A hard
  disk may draw more power than the Zero gives: it needs a powered hub, or a supply of its own.
* Power that holds up when a USB device is plugged in. The Zero neither limits what a device draws
  nor warns of low voltage: powered from a computer's USB port, it may restart as a stick is plugged
  in, and lose all that was not saved. Plug devices into a powered hub, or in before powering on.
* For OpenPGP keys, a USB stick, and a YubiKey to take their subkeys. A copy on paper takes a
  printer that a cable connects to a computer on no network, or a pen. To read its QR code back with
  a Pi camera, the system has to be enhanced and rebuilt to support one.
* For certificate authorities, a USB stick for the root authority, one for the client authority if
  you run it, one for their backups, and one to carry requests and certificates. A server authority
  that signs on a networked computer also takes a YubiKey, which holds its key.


Quick Start
-----------

1. Build the image, with the time zone and the keyboard layout that the system is to start with,
   which the login prompt already has:

   ```shell
   make docker-pi0-trust-image LFS_TIMEZONE=Europe/Brussels LFS_KEYMAP=dvorak
   ```

2. Explore it in an emulated host:

   ```shell
   ./lfs qemu image/pi0-trust.img
   ```

   The image stays unmodified: the writes go to an overlay.

3. Flash the image on an SD card. This erases the device, so check its name first, with `lsblk`, or
   `diskutil list` on macOS, and unmount what the computer mounted of it (`umount`, or
   `diskutil unmountDisk`):

   ```shell
   sudo dd if=image/pi0-trust.img of=/dev/$SD_CARD_DEV bs=4M conv=fsync status=progress
   ```

4. Boot the SD card on the Pi, and log in on the display or the serial console.


Checking the Card
-----------------

Whoever has had the SD card may have changed what the Pi runs. The system writes nothing to it, so a
trusted computer can compare it with the image that was flashed. Right after flashing, take the card
out and put it back first, so that the computer reads the card and not its own memory. The computer
must not write to the card either, as some do when they mount it:

```shell
sudo cmp image/pi0-trust.img /dev/$SD_CARD_DEV
```

The card holds the image if all that `cmp` reports is that the image ends first
(`EOF on image/pi0-trust.img`), and no difference. Keep that image: another build, even of the same
sources, makes a different one. Keep the card with the USB stick for the keys.


Accounts
--------

The system has two accounts: `root`, and `$LFS_USER`, by default the user who built the image.
Neither has a password unless `LFS_ROOT_PASSWORD` or `LFS_PASSWORD`, respectively, sets one when the
image is built, and an account without one is open to whoever is at the console. Set both if others
can reach the console of a running Pi. A password guards the console, not the SD card, which holds
its hash and which nothing checks at boot.

The regular account runs two commands as root, without a password: those that open and close an
encrypted stick for the keys. `doas` runs them for it, as `/etc/doas.conf` permits, and is the only
setuid program of the system.


Testing
-------

`make pi0-trust-test` runs the tests of [`pi0-trust/test/`](pi0-trust/test) in QEMU's emulation of
the Zero ([README, Tests](../README.md#tests)).

`LFS_QEMU_EXTRA` gives QEMU USB devices: a smart card reader (`-device usb-ccid`), and sticks and
drives, each from a disk image. This one starts blank, keeps what the system writes to it, and is
large enough for the partitioning example of `pi0-trust(7)`:

```shell
qemu-img create -f raw image/drive.img 4G
LFS_QEMU_EXTRA="-drive if=none,id=drive,file=image/drive.img,format=raw
                -device usb-storage,id=drive,drive=drive" ./lfs qemu image/pi0-trust.img
```

Or QEMU's monitor, which Ctrl-A c switches the console to and back, plugs it into a running system:

```text
drive_add 0 if=none,id=drive,file=image/drive.img,format=raw
device_add usb-storage,id=drive,drive=drive
```

`device_del drive` pulls it out, however it went in.

QEMU emulates no YubiKey, sets up no framebuffer and carries no key presses from a USB keyboard:
those can only be tried on the Pi.
