: ${package_version:=2.10.0}
: ${package_source:=https://mirrors.edge.kernel.org/pub/linux/utils/kbd/kbd-$package_version.tar.xz}
: ${package_source_hash:=sha256:6e5ca4f8d76ee9e3a8db700b667f13e12aac9933828a64e1aaad93d26be9b479}
: ${package_description:=setfont, which loads fonts for the virtual terminals.}
: ${package_license:=GPL-2.0-or-later AND LGPL-2.0-or-later AND LGPL-2.1-or-later}
: ${package_cpe:=a:kbd-project:kbd:$package_version}

prepare() {
    case $package_component in
        kbd)
            # Only setfont, for fonts as they are: none of the libraries that unpack compressed
            # files. vlock is for PAM, which nothing here locks a terminal with.
            $package_source_dir/configure \
                ${host:+--host=$host} \
                ${build:+--build=$build} \
                ${prefix:+--prefix=$prefix} \
                --disable-nls \
                --disable-tests \
                --disable-vlock \
                --disable-compress \
                --without-zlib \
                --without-bzip2 \
                --without-lzma \
                --without-zstd
            ;;
        *)
            default_prepare
            ;;
    esac
}

build() {
    case $package_component in
        kbd)
            # setfont, and the libraries of the sources that it links statically, in their order.
            make -C src/libcommon
            make -C src/libkbdfile
            make -C src/libkfont
            make -C src setfont
            make -C docs/man/man8 setfont.8
            ;;
        *)
            default_build
            ;;
    esac
}

install() {
    case $package_component in
        kbd)
            mkdir -pv $package_install_dir$prefix/bin $package_install_dir$prefix/share/man/man8
            cp -v src/setfont $package_install_dir$prefix/bin/
            cp -v docs/man/man8/setfont.8 $package_install_dir$prefix/share/man/man8/
            move_to_docs_component
            ;;
        *)
            default_install
            ;;
    esac
}
