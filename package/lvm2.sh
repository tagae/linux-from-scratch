: ${package_version:=2.03.44}
: ${package_source:=https://sourceware.org/ftp/lvm2/releases/LVM2.$package_version.tgz}
: ${package_source_hash:=sha256:42f829927d2d459f5733fcdb38a5bf2455a8b84072193092450a9c69d6596eca}
: ${package_description:=Library and tool of the device mapper, from LVM2.}
: ${package_license:=GPL-2.0-only AND LGPL-2.1-only}
: ${package_cpe:=a:redhat:lvm2:$package_version}

# The archive names its directory after the project.
package_source_dir=$source_dir/LVM2.$package_version

prepare() {
    case $package_component in
        lvm2)
            # The device mapper alone is built, with the udev rules that make the links of its
            # devices, such as those of the labels of their file systems, and which libdevmapper
            # waits for. The programs of LVM, and what only they use, are left out. configure cannot
            # run its tests of malloc and realloc when it cross compiles.
            env ${host:+ac_cv_func_malloc_0_nonnull=yes ac_cv_func_realloc_0_nonnull=yes} \
                $package_source_dir/configure \
                ${host:+--host=$host} \
                ${build:+--build=$build} \
                ${prefix:+--prefix=$prefix} \
                --enable-pkgconfig \
                --enable-udev_sync \
                --enable-udev_rules \
                --without-libaio \
                --disable-selinux \
                --disable-blkid_wiping \
                --disable-blkdeactivate \
                --with-vdo=none
            ;;
        *)
            default_prepare
            ;;
    esac
}

build() {
    case $package_component in
        lvm2)
            make device-mapper
            ;;
        *)
            default_build
            ;;
    esac
}

install() {
    case $package_component in
        lvm2)
            # The install builds dmsetup, with more than one make in its directory: one job at a
            # time, so that they do not write its files at once.
            make -j1 install_device-mapper DESTDIR=$package_install_dir
            move_to_dev_component
            move_to_docs_component
            ;;
        dev)
            install_component
            ;;
        *)
            default_install
            ;;
    esac
}
