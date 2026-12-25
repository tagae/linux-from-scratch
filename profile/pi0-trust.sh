# A Raspberry Pi Zero as an air-gapped computer for private, sensitive work (profile/pi0-trust.md):
# OpenPGP keys and YubiKeys, certificate authorities, and USB sticks and drives. There is no network
# and no key server; the system keeps nothing across boots; and what goes in or out of it goes over
# USB, the serial console, or the console on an HDMI display with a USB keyboard.
#
# The key's smart card interface is reached through pcscd (pcsc-lite with the CCID driver), started
# by systemd when a program connects to it, and its FIDO2 and OTP interfaces through hidraw.
# GnuPG's scdaemon reaches the key through pcscd as well, not through its own CCID driver over
# libusb (etc/gnupg/scdaemon.conf of the profile), so that gpg and ykman can share it.

# The system ships the manual and Info pages of its packages, the C library's among them, which the
# toolchain installs, and programs to read them.
man=yes
info=yes

lfs_system_toolchain glibc
# glibc loads libgcc_s to unwind stacks.
lfs_system_install gcc#runtime
# The locale of the shells (etc/profile), without whose UTF-8 tmux does not start.
lfs_system_install glibc#c-utf8

# Every package below that has completions for bash installs them, for bash-completion to load.
bash_completion=yes

#===[ Manual page tools ]===

# What makes manual pages from their sources: kmod's with scdoc, and shadow's, systemd's, D-Bus's
# and polkit's from DocBook, with xsltproc and DocBook's definitions and stylesheets. Linux-PAM's
# are in DocBook 5, whose schema and stylesheets are others.
lfs_tools_install scdoc
(
    # Where xsltproc finds the XML catalog (docbook-xsl's), in the tools rather than in the build
    # machine's /etc.
    sysconfdir=$LFS_TOOL_DIR/etc
    lfs_tools_install libxml2
)
lfs_tools_install libxslt
lfs_tools_install docbook-xml
lfs_tools_install docbook-xsl
lfs_tools_install docbook5-xml
lfs_tools_install docbook-xsl-ns

#===[ Base ]===

lfs_system_install dash

lfs_system_install kmod
lfs_sysroot_install kmod#dev
(
    # Strong hashes for new passwords, and glibc's for checking older ones.
    hashes=strong,glibc
    lfs_system_install libxcrypt
    lfs_sysroot_install libxcrypt#dev
)
# Linux-PAM, which login asks to authenticate an account and to open its session, as the
# configuration of the profile (etc/pam.d) says, and which links libxcrypt, to check the passwords.
# systemd's pam_systemd (below) registers the session with logind.
lfs_system_install linux-pam
lfs_sysroot_install linux-pam#dev
( pam=yes; lfs_system_install shadow )

# The terminal library that procps' top and tmux link.
(
    shared=yes stripping=no
    # The descriptions of the terminals these systems meet are built into the library: no database.
    fallbacks=dumb,linux,tmux-256color,vt100,vt220,xterm,xterm-256color
    pc_files=yes pkg_config_libdir=/usr/lib/pkgconfig
    lfs_system_install ncurses
    lfs_sysroot_install ncurses#dev
)

# bash, root's shell, for the line editing, file completion and history that readline gives it; dash
# stays the system's sh, which scripts run in. Readline reads the terminal descriptions that ncurses
# holds.
(
    termcap_lib=ncursesw
    lfs_system_install bash
)

# bash-completion, with which Tab also completes what a command takes: options, units, the names of
# manual pages. etc/profile loads it.
lfs_system_install bash-completion

# systemd's libudev alone, which util-linux, libfido2 and the device mapper are built against, and
# systemd, which installs it into the system (below), is built after them.
( package_variant=libudev; lfs_sysroot_install systemd )

# util-linux: mount and umount, agetty and sulogin, which systemd and the key procedure run; libblkid
# and libmount, which systemd links; fdisk, sfdisk and cfdisk, which partition USB sticks and drives,
# with libfdisk, libsmartcols and libuuid under them; blkid and lsblk, which tell what a device
# holds, and findmnt, which tells what is mounted where; wipefs, which erases the signatures of file
# systems, and blockdev, which tells and sets what a device is like; dmesg, to read the kernel log;
# setterm, which sets the size of the serial console's terminal (etc/profile); and more, which
# zmore, xzmore and bzmore page through compressed files with. With libudev, lsblk and findmnt tell
# every account the file system types and labels that udev probed.
(
    bindir=/usr/bin sbindir=/usr/sbin libdir=/usr/lib
    libblkid=yes libmount=yes libfdisk=yes libsmartcols=yes libuuid=yes
    fdisks=yes mount=yes blkid=yes agetty=yes sulogin=yes dmesg=yes more=yes
    lsblk=yes findmnt=yes wipefs=yes blockdev=yes setterm=yes udev=yes
    lfs_system_install util-linux
    lfs_sysroot_install util-linux#dev
)

# libseccomp, which systemd links to filter the system calls of its units, as they ask for it.
lfs_system_install libseccomp
lfs_sysroot_install libseccomp#dev

#===[ Kernel and boot ]===

# The kernel, with the serial console, a console on an HDMI display with a USB keyboard, btrfs (the
# root file system's, and that of sticks and drives), exFAT, ext4 and FAT file systems (sticks and
# drives), encrypted block devices (LUKS), its self-protection, loadable modules, overlay file
# systems (memory over the read-only root), the options that systemd relies on, USB devices
# (YubiKeys, USB sticks, drives and card readers, also from user space through /dev/bus/usb), HID
# devices on USB as /dev/hidraw*, and the zeroing of memory as it is freed, which keeps secrets from
# outliving the programs that held them. The firmware's bootloader and configuration start it from
# the FAT partition of the Pi layout.
(
    capabilities="btrfs console display-console dm-crypt exfat ext4 fat hardening hidraw modules overlay sensors serial-console systemd usb usb-storage zero-on-free"
    lfs_system_install linux
)
lfs_system_install firmware
# The root file system is read-only, so that the system keeps nothing of what is done on it: what is
# written to /etc, the home directories and /var goes to memory, through the overlays of the profile
# (etc.mount, home.mount, root.mount, var.mount), and /tmp is systemd's tmpfs. The boot partition is
# not mounted. The clock, which the Pi has no battery for, starts every boot at the time the image
# was made.
(
    read_only_root=yes
    display_console=yes
    # The colors of the virtual terminals, those of the Tango palette, on black: the kernel's own
    # dark blue is hard to read there.
    kernel_args="vt.default_red=0,204,78,196,52,117,6,211,85,239,138,252,114,173,52,238\
 vt.default_grn=0,0,154,160,101,80,152,215,87,41,226,233,159,127,226,238\
 vt.default_blu=0,0,6,0,164,123,154,207,83,41,52,79,207,168,226,236"
    lfs_system_install boot
)

#===[ Console font and keyboard layouts ]===

# setfont and loadkeys, with which systemd loads the font and the keymap of the virtual terminals
# that etc/vconsole.conf of the profile names, and the keymaps that localectl chooses from. The font
# is GNU Unifont's APL one, which has the rounded corners and half lines of the issue; Spleen has
# larger sizes, and more letters, for the account to set on its terminal with setfont.
lfs_system_install kbd
lfs_system_install unifont
lfs_system_install spleen

#===[ Libraries and tools ]===

# The compression library that GnuPG, libfido2, cryptsetup and Python link.
lfs_system_install zlib
lfs_sysroot_install zlib#dev

# The GNU tools for the console: the core utilities, find and xargs, grep, sed, gawk, diff and cmp,
# which compare files and directories, and tar, which packs files into an archive and unpacks one,
# with gzip, xz and bzip2, which tar runs to compress it (-z, -J and -j, and -a by the suffix), and
# which compress and decompress single files too; and less, which pages through text, and through
# compressed files with zless, xzless and bzless.
(
    # One program for all the utilities, which otherwise carry a copy of the same library each.
    single_binary=symlinks
    lfs_system_install coreutils
)
lfs_system_install findutils
lfs_system_install grep
lfs_system_install sed
lfs_system_install gawk
lfs_system_install diffutils
lfs_system_install tar
lfs_system_install less
(
    zless=yes zmore=yes
    lfs_system_install gzip
)
lfs_system_install xz
lfs_sysroot_install xz#dev
lfs_system_install bzip2
lfs_sysroot_install bzip2#dev

# file, which tells what a file holds, compressed ones included (-z), and filters its own system
# calls as it does so. The build machine's file compiles its database of file types.
lfs_tools_install file
(
    zlib=yes bzlib=yes xzlib=yes seccomp=yes
    lfs_system_install file
)

# man and info, which read the manual and Info pages that the packages install; man shows them in
# less.
(
    less=yes
    lfs_system_install mandoc
)
lfs_system_install texinfo
# The Linux man-pages: of the system calls, the C library, devices, file formats (the files of /etc
# among them) and glibc's commands, which the releases of Linux and glibc have none of.
lfs_system_install man-pages

(
    # libcrypto, which libfido2, cryptsetup, systemd, cryptography and ssh-keygen link, and the
    # openssl program, which runs the certificate authority (below): not the legacy provider, nor
    # the directories for certificates and configuration, whose openssl.cnf is the profile's.
    disable=legacy ssldirs=no
    lfs_system_install openssl
    lfs_sysroot_install openssl#dev
)

#===[ Certificate authority ]===

# The openssl program (above) runs an X.509 authority, as etc/ssl/openssl.cnf of the profile
# configures it, and OpenSSH's ssh-keygen, which links libcrypto, signs SSH certificates.
# pi0-ca(7) has the steps.
lfs_system_install openssh

#===[ FIDO2 security keys ]===

# libfido2's tools (fido2-token, fido2-cred and fido2-assert) drive the key's FIDO2 interface
# through /dev/hidraw*. libfido2 links systemd's libudev, and zlib.
lfs_system_install libcbor
lfs_sysroot_install libcbor#dev
lfs_system_install libfido2
lfs_sysroot_install libfido2#dev

#===[ Encrypted sticks and drives ]===

# cryptsetup sets up LUKS, with the device mapper's library and tool (LVM2), popt, which parses its
# command line, and json-c, which reads the header. util-linux's libuuid and libblkid are under it
# too. crypttab(5) of the profile names the device of the encrypted stick of the keys, which
# systemd unlocks with a passphrase or a FIDO2 security key, as pi0-trust(7) tells.
lfs_system_install popt
lfs_sysroot_install popt#dev
lfs_system_install json-c
lfs_sysroot_install json-c#dev
lfs_system_install lvm2
lfs_sysroot_install lvm2#dev
lfs_system_install cryptsetup
lfs_sysroot_install cryptsetup#dev
# doas (OpenDoas), with which the regular account runs as root what etc/doas.conf of the profile
# permits: opening and closing the encrypted stick, and nothing else. It is the only setuid
# program of the system.
lfs_system_install opendoas

#===[ Editors ]===

# nano, which shows its keys on the screen (etc/nanorc), and mg, which has those of Emacs. Both
# link ncurses.
lfs_system_install nano
lfs_system_install mg

#===[ systemd ]===

# systemd, with the strict minimum it needs to boot the system and log root in on the console: it
# mounts the file systems, and runs the services and the journal; and D-Bus, for its tools. Its
# logind keeps each login as a session, so that the processes of a login, a tmux session that
# outlives it among them, stop before the file systems unmount at poweroff. It also unlocks
# encrypted devices, and systemd-cryptenroll enrols a FIDO2 security key for one. It holds
# udev's hardware database, which names the vendors and products of USB devices (lsusb, below): the
# root is read-only, so it is compiled as systemd is installed, with systemd-hwdb of the build
# machine.
( hwdb=yes; lfs_tools_install systemd )
(
    hwdb=yes
    # timedatectl, with which the regular account sets the clock, as polkit lets it.
    timedated=yes
    # logind, whose poweroff and reboot the regular account runs, as polkit lets it.
    logind=yes
    # The setup of the display's font and keymap, with setfont and loadkeys (above), and localectl,
    # with which the regular account changes the keymap, as polkit lets it.
    vconsole=yes
    localed=yes
    libcryptsetup=yes libfido2=yes openssl=yes
    lfs_system_install systemd
)
lfs_sysroot_install systemd#dev
# logind starts a login on a virtual terminal that is switched to (Alt-F2...) as the unit autovt@,
# the alias that `systemctl enable getty@.service` makes.
mkdir -pv $system_dir/etc/systemd/system
ln -sv /usr/lib/systemd/system/getty@.service $system_dir/etc/systemd/system/autovt@.service

# D-Bus, which systemctl, timedatectl, busctl and systemd-run reach systemd through (systemctl, for
# any user but root), started by its socket. polkit (below) says what an account other than root
# changes through it. It reads its configuration with expat, and links systemd's libsystemd.
lfs_system_install expat
lfs_sysroot_install expat#dev
lfs_system_install dbus

#===[ GnuPG ]===

lfs_system_install libgpg-error
lfs_sysroot_install libgpg-error#dev

# Without udev, libusb finds the devices through sysfs. pcsc-lite and ccid below use it too.
lfs_system_install libusb
lfs_sysroot_install libusb#dev

(
    # The packages below look for libgpg-error with gpgrt-config, a script that runs on the build
    # machine and tells where the sysroot keeps it, not the one they would find there.
    export GPGRT_CONFIG=$sysroot/usr/bin/gpgrt-config

    lfs_system_install libassuan
    lfs_sysroot_install libassuan#dev
    lfs_system_install libgcrypt
    lfs_sysroot_install libgcrypt#dev
    lfs_system_install libksba
    lfs_sysroot_install libksba#dev
    lfs_system_install npth
    lfs_sysroot_install npth#dev

    (
        # Only gpg, gpg-agent and scdaemon, with nothing that reaches the network or handles X.509
        # certificates. The CCID driver is required, so that a missing libusb is an error.
        sysconfdir=/etc
        ccid_driver=yes
        lfs_system_install gnupg
    )

    (
        # Asks for passphrases and PINs on the terminal.
        pinentry_tty=yes
        lfs_system_install pinentry
    )
)

# A copy of a secret key on paper: paperkey takes its secret parts alone, as text, and qrencode makes
# a QR code of them. pi0-pgp(7) has the steps.
lfs_system_install paperkey
lfs_system_install qrencode

#===[ USB devices ]===

# lsusb lists the USB devices that are plugged in: their buses, ports and IDs, and with -v their
# descriptors. It links libusb and systemd's libudev, whose hardware database (above) names the
# vendors and products.
lfs_system_install usbutils

#===[ USB storage ]===

# util-linux's fdisk, sfdisk and cfdisk (above) partition sticks and drives. mkfs.fat, mkfs.exfat,
# mkfs.ext4 and mkfs.btrfs make their file systems, which fsck.fat, fsck.exfat, e2fsck and
# `btrfs check` check; fatlabel, exfatlabel, e2label and `btrfs filesystem label` name them. dd, of
# the core utilities, copies devices. The programs of exfatprogs, e2fsprogs and btrfs-progs link
# util-linux's libuuid and libblkid.
lfs_system_install dosfstools
lfs_system_install exfatprogs
lfs_system_install e2fsprogs
lfs_system_install btrfs-progs

# rsync copies directory trees from one file system to another, and brings a copy up to date by
# transferring only what changed. It links popt and zlib, which the system has, not its own copies.
# It has no network to speak of, so none of the libraries that speed up transfers over one.
(
    popt=yes zlib=yes
    lfs_system_install rsync
)

# The sticks' mount points (mnt-keys.mount, for the keys, and mnt-usb\x2dstorage.mount), which
# systemd cannot make on the read-only root.
mkdir -pv $system_dir/mnt/keys $system_dir/mnt/usb-storage

#===[ Processes and memory ]===

# ps, top, free, pgrep and the like, from procps-ng. top links ncurses; kill is dash's built-in.
lfs_system_install procps-ng

#===[ Terminal multiplexer ]===

# tmux, which runs several shells on one console, and keeps them running while it is
# detached from. It links ncurses, and libevent for its event loop.
lfs_system_install libevent
lfs_sysroot_install libevent#dev
(
    # What runs in tmux meets this terminal, whose description ncurses holds (above).
    default_term=tmux-256color
    lfs_system_install tmux
)

#===[ Time zones ]===

# The time zone database, for the image's LFS_TIMEZONE and for programs that show local times.
# Without it, a system keeps UTC.
lfs_system_install tzdata

#===[ YubiKey Manager ]===

# ykman is a Python program: it needs ctypes, which needs libffi, cryptography, and pyscard for
# pcscd, besides pure Python libraries. pcscd links systemd's libraries and is started by its
# socket, as its own account, which ccid's udev rules give the readers to; Python links zlib.
lfs_system_install pcsc-lite
lfs_sysroot_install pcsc-lite#dev
lfs_system_install ccid

lfs_system_install libffi
lfs_sysroot_install libffi#dev
(
    # The kernel lacks IPv6.
    ipv6=no
    # Python links the system's expat, which D-Bus (above) reads its configuration with.
    system_expat=yes
    lfs_system_install python
    lfs_sysroot_install python#dev
)

# cryptography is Rust, which a prebuilt Rust toolchain compiles, and C code that cffi generates on
# the build machine, whose Python then needs cffi, and libffi under it.
lfs_tools_install rust
lfs_tools_install libffi
lfs_tools_install libffi#dev
lfs_tools_install python/setuptools
lfs_tools_install python/pycparser
lfs_tools_install python/cffi

# pyscard's code for PC/SC is generated by SWIG.
lfs_tools_install swig

lfs_system_install python/pycparser
lfs_system_install python/cffi
lfs_system_install python/cryptography

lfs_system_install python/pyscard

# What ykman imports. Left out are the libraries of keyring's backend for a secret service over
# D-Bus, which the systems have none of: keyring has no backend, and ykman then reports that it
# cannot remember a password. The packages carry no metadata, in which keyring would look for backends.
lfs_system_install python/six
lfs_system_install python/dateutil
lfs_system_install python/pskc
lfs_system_install python/click
lfs_system_install python/more-itertools
lfs_system_install python/jaraco-classes
lfs_system_install python/jaraco-context
lfs_system_install python/jaraco-functools
lfs_system_install python/keyring
lfs_system_install python/fido2
lfs_system_install python/yubikey-manager

#===[ Colors ]===

# vivid, which makes the LS_COLORS that colors the listings of ls (etc/profile). It is Rust, which
# the prebuilt toolchain above compiles, and embeds its themes.
lfs_system_install vivid

#===[ Polkit ]===

# polkit, which systemd, logind and timedated ask over D-Bus whether an account may change what it
# asks to, such as power the machine off or set the clock, and whose rules (etc/polkit-1/rules.d of
# the profile) answer. It needs GLib, which needs PCRE2 (and libffi and libmount above), and runs
# its rules in JavaScript, with duktape. GLib's code generators run on the build machine, besides
# its libraries on the Zero.
lfs_tools_install pcre2
lfs_tools_install pcre2#dev
lfs_tools_install glib
lfs_tools_install glib#dev

lfs_system_install pcre2
lfs_sysroot_install pcre2#dev
lfs_system_install glib
lfs_sysroot_install glib#dev
lfs_system_install duktape
lfs_sysroot_install duktape#dev
lfs_sysroot_install dbus#dev
lfs_system_install polkit

#===[ Accounts ]===

# root logs in with bash, and with no password unless LFS_ROOT_PASSWORD sets one.
( root_shell=/bin/bash; lfs_system_set_root )

# A regular account besides root, for working with keys and USB storage without administrative
# rights, but for the opening and closing of the encrypted stick with doas (above): LFS_USER, of
# the group `users`, with bash for shell. Its group reaches the security keys' hidraw devices and
# the devices of USB sticks and drives (the profile's udev rules), and the files of the sticks
# that mnt-usb\x2dstorage.mount mounts.
(
    user_shell=/bin/bash
    lfs_system_add_user
)
