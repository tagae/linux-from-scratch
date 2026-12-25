: ${package_version:=1.12.5}
: ${package_source:=https://gnupg.org/ftp/gcrypt/libgcrypt/libgcrypt-$package_version.tar.bz2}
: ${package_source_hash:=sha256:e44f3071bd66b6b06b7982af42bef28001984f7ea240f9fa74b575202686cbdd}
: ${package_description:=Cryptographic library of GnuPG.}
: ${package_license:=LGPL-2.1-or-later AND BSD-3-Clause AND (CC0-1.0 OR Apache-2.0)}

prepare() {
    case $package_component in
        libgcrypt)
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
        libgcrypt)
            make
            ;;
        *)
            default_build
            ;;
    esac
}

install() {
    case $package_component in
        libgcrypt)
            make install DESTDIR=$package_install_dir
            # Programs to develop libgcrypt: a dumper of S-expressions, a calculator of
            # multi-precision integers, and the HMAC-SHA256 of its self-checks.
            rm -v $package_install_dir$prefix/bin/dumpsexp $package_install_dir$prefix/bin/mpicalc \
                $package_install_dir$prefix/bin/hmac256
            rm -fv $package_install_dir$prefix/share/man/man1/hmac256.1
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
