: ${package_version:=020}
: ${package_source:=https://www.kernel.org/pub/linux/utils/usb/usbutils/usbutils-$package_version.tar.xz}
: ${package_source_hash:=sha256:20287d68fcd9ebb50a05ba0645a4af7583bd8dfc7307215ba121e4bc6d057aa1}
: ${package_description:=Programs to list USB devices.}
: ${package_license:=GPL-2.0-only AND GPL-2.0-or-later AND MIT AND CC0-1.0}

prepare() {
    meson_prepare

    # lsusb reads the names of vendors and products from udev's hardware database, through
    # libudev, which is systemd's.
    meson setup $package_source_dir \
        --cross-file cross.ini \
        ${prefix:+--prefix=$prefix} \
        --libdir=lib \
        --buildtype=release
}

build() {
    ninja
}

install() {
    DESTDIR=$package_install_dir ninja install
    cd $package_install_dir

    # Only lsusb: usbhid-dump and usb-devices are for debugging drivers, and lsusb.py reads the
    # names of the devices from usb.ids, which the system lacks.
    rm -v usr/bin/usbhid-dump usr/bin/usb-devices usr/bin/lsusb.py
    rm -v usr/share/man/man8/usbhid-dump.8 usr/share/man/man1/usb-devices.1 \
        usr/share/man/man1/lsusb.py.1

    move_to_docs_component
}
