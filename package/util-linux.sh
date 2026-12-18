: ${package_version:=2.42.4}
: ${package_source:=https://www.kernel.org/pub/linux/utils/util-linux/v${package_version%.*}/util-linux-$package_version.tar.xz}
: ${package_source_hash:=sha256:fbd62a100ab7bb8746ba0661255c3c48185b1e9021507c624da01fbc696330ec}
: ${package_description:=Essential Linux system utilities and libraries.}
: ${package_license:=GPL-1.0-or-later AND GPL-2.0-or-later AND LGPL-2.1-or-later AND BSD-3-Clause}
: ${package_patches:=enable-findmnt-blockdev.patch}

prepare() {
    case $package_component in
        util-linux)
            # libsystemd and libudev are systemd's, which is built after util-linux; libudev alone
            # can be built before it, as the variant `libudev` of systemd.
            : ${all_programs:=no} ${python:=no} ${systemd:=no} ${udev:=no}
            : ${makeinstall_chown:=no} ${makeinstall_setuid:=no} ${bash_completion:=no}

            # findmnt and blockdev have no --enable switch, which --disable-all-programs would
            # override: the patch has configure take the variables enable_findmnt and
            # enable_blockdev, which its arguments set.
            # configure asks the ncurses*-config scripts that it finds before pkg-config. In a cross
            # build, those are the build machine's, which would give the programs the directory of its
            # libraries as their RPATH: `false` in their place, which tells no version, leaves the
            # answer to pkg-config, which sees the sysroot.
            env ${host:+NCURSESW6_CONFIG=false NCURSESW5_CONFIG=false} \
                ${host:+NCURSES6_CONFIG=false NCURSES5_CONFIG=false} \
            $package_source_dir/configure \
                ${host:+--host=$host} \
                ${build:+--build=$build} \
                ${prefix:+--prefix=$prefix} \
                ${sysroot:+--with-sysroot=$sysroot} \
                ${bindir:+--bindir=$bindir} \
                ${libdir:+--libdir=$libdir} \
                ${sbindir:+--sbindir=$sbindir} \
                ${nls:+--enable-nls=$nls} \
                ${all_programs:+--enable-all-programs=$all_programs} \
                ${libblkid:+--enable-libblkid=$libblkid} \
                ${libuuid:+--enable-libuuid=$libuuid} \
                ${libmount:+--enable-libmount=$libmount} \
                ${libfdisk:+--enable-libfdisk=$libfdisk} \
                ${libsmartcols:+--enable-libsmartcols=$libsmartcols} \
                ${mount:+--enable-mount=$mount} \
                ${blkid:+--enable-blkid=$blkid} \
                ${fdisks:+--enable-fdisks=$fdisks} \
                ${agetty:+--enable-agetty=$agetty} \
                ${sulogin:+--enable-sulogin=$sulogin} \
                ${dmesg:+--enable-dmesg=$dmesg} \
                ${lsblk:+--enable-lsblk=$lsblk} \
                ${findmnt:+enable_findmnt=$findmnt} \
                ${wipefs:+--enable-wipefs=$wipefs} \
                ${blockdev:+enable_blockdev=$blockdev} \
                ${more:+--enable-more=$more} \
                ${setterm:+--enable-setterm=$setterm} \
                ${python:+--with-python=$python} \
                ${systemd:+--with-systemd=$systemd} \
                ${udev:+--with-udev=$udev} \
                ${makeinstall_chown:+--enable-makeinstall-chown=$makeinstall_chown} \
                ${makeinstall_setuid:+--enable-makeinstall-setuid=$makeinstall_setuid} \
                --disable-static \
                --enable-bash-completion=$bash_completion \
                --with-bashcompletiondir=$prefix/share/bash-completion/completions
            ;;
        *)
            default_prepare
            ;;
    esac
}

build() {
    case $package_component in
        util-linux)
            make
            ;;
        *)
            default_build
            ;;
    esac
}

install() {
    case $package_component in
        util-linux)
            make install DESTDIR=$package_install_dir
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
