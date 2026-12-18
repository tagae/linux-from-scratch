: ${package_version:=2.10.0}
: ${package_source:=https://mirrors.edge.kernel.org/pub/linux/utils/kbd/kbd-$package_version.tar.xz}
: ${package_source_hash:=sha256:6e5ca4f8d76ee9e3a8db700b667f13e12aac9933828a64e1aaad93d26be9b479}
: ${package_description:=setfont and loadkeys, which load fonts and keyboard layouts into the virtual terminals, and the layouts.}
: ${package_license:=GPL-2.0-or-later AND LGPL-2.0-or-later AND LGPL-2.1-or-later}
: ${package_cpe:=a:kbd-project:kbd:$package_version}

prepare() {
    case $package_component in
        kbd)
            # setfont and loadkeys, for fonts and keymaps as they are: none of the libraries that
            # unpack compressed files, nor xkbcommon, which makes keymaps from X11's. vlock is for
            # PAM, which nothing here locks a terminal with.
            $package_source_dir/configure \
                ${host:+--host=$host} \
                ${build:+--build=$build} \
                ${prefix:+--prefix=$prefix} \
                --disable-nls \
                --disable-tests \
                --disable-vlock \
                --disable-compress \
                --disable-xkb \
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
            # setfont and loadkeys, and the libraries of the sources that they link, in their order.
            make -C src/libcommon
            make -C src/libkbdfile
            make -C src/libkfont
            make -C src/libkeymap
            make -C src setfont loadkeys
            make -C docs/man/man1 loadkeys.1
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
            local share=$package_install_dir$prefix/share
            mkdir -pv $package_install_dir$prefix/bin $share/man/man1 $share/man/man5 \
                $share/man/man8 $share/keymaps
            cp -v src/setfont src/loadkeys $package_install_dir$prefix/bin/
            cp -v docs/man/man1/loadkeys.1 $share/man/man1/
            cp -v $package_source_dir/docs/man/man5/keymaps.5 $share/man/man5/
            cp -v docs/man/man8/setfont.8 $share/man/man8/
            # The layouts of PC keyboards, as USB keyboards are to the kernel, and what they
            # include, without the notes and the tools that sit beside them.
            cp -R $package_source_dir/data/keymaps/i386 $package_source_dir/data/keymaps/include \
                $share/keymaps/
            rm -r $share/keymaps/i386/mk_modmap
            find $share/keymaps \( -name 'README*' -o -name '*.doc' -o -name '*.m4' \) -delete
            move_to_docs_component
            ;;
        *)
            default_install
            ;;
    esac
}
