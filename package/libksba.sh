: ${package_version:=1.9.2}
: ${package_source:=https://gnupg.org/ftp/gcrypt/libksba/libksba-$package_version.tar.bz2}
: ${package_source_hash:=sha256:c7e7cf0fa8c556bcd80758bf2dc842bc023fd07461ea684789029db4252c1122}
: ${package_description:=X.509 certificates and CMS library of GnuPG.}
: ${package_license:=LGPL-3.0-or-later OR GPL-2.0-or-later}

prepare() {
    case $package_component in
        libksba)
            if docs_wanted; then doc=enable; else doc=disable; fi

            $package_source_dir/configure \
                ${host:+--host=$host} \
                ${build:+--build=$build} \
                ${prefix:+--prefix=$prefix} \
                ${sysroot:+--with-sysroot=$sysroot} \
                --disable-static \
                --$doc-doc
            ;;
        *)
            default_prepare
            ;;
    esac
}

build() {
    case $package_component in
        libksba)
            make
            ;;
        *)
            default_build
            ;;
    esac
}

install() {
    case $package_component in
        libksba)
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
