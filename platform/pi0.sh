# A Raspberry Pi Zero, whose firmware boots the kernel from the FAT partition of the Pi layout.

readonly kernel_arch=arm
readonly target_arch=arm
readonly target_eabi=eabihf

# https://gcc.gnu.org/onlinedocs/gcc/ARM-Options.html
readonly target_gcc_arch=armv6kz
readonly target_gcc_tune=arm1176jzf-s
readonly target_gcc_abi=aapcs-linux
readonly target_gcc_fpu=vfpv2
readonly target_gcc_float=hard

readonly dev_tree_blob=broadcom/bcm2835-rpi-zero.dtb

# What the SoC's boot ROM loads from the FAT boot partition: the bootloader, and the GPU firmware
# that starts the kernel.
readonly firmware_files="bootcode.bin start.elf fixup.dat"

# raspi0 emulates a BCM2835 SOC.
# mon:stdio connects the single UART (PL011) to the terminal; Ctrl-A C escapes to the QEMU monitor.
readonly qemu_flags="\
    -M raspi0 -m 512 \
    -display none \
    -serial mon:stdio"

# Kernel command line fragment specific to this platform: the serial console, which shows every
# message of the kernel, debug ones too (loglevel=8, which `dmesg -n` changes while it runs), the
# root file system on the SD card's second partition, and the type of the terminal on the console,
# for systemd itself (systemd.tty.term.console) and for the login there
# (systemd.tty.term.ttyAMA0): an xterm, which terminal emulators and tmux understand, with their
# colours. Without it, systemd asks the terminal, with a sequence that some terminal programs print,
# and takes only an answer that a terminfo database describes, which the systems have none of.
# loglevel comes before earlycon, which prints what the kernel logged until then at the level in
# force: after it, the first messages are lost.
readonly kernel_cmdline="loglevel=8 earlycon=pl011,0x20201000 console=ttyAMA0,115200 \
root=/dev/mmcblk0p2 systemd.tty.term.console=xterm-256color \
systemd.tty.term.ttyAMA0=xterm-256color"

# What QEMU adds to the system's kernel command line (cmdline.txt): `rootdelay` lets the emulated SD
# card settle, and `initcall_blacklist` works around a known QEMU pm-driver hang on this machine
# model.
readonly qemu_append="rootdelay=5 initcall_blacklist=bcm2835_pm_driver_init"

# Disk drive interface name.
readonly qemu_disk_if=sd

# FAT boot partition (kernel.img/config.txt/DTB, for real hardware).
readonly image_layout=pi
