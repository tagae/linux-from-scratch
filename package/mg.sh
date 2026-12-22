: ${package_version:=4.8}
: ${package_source:=https://github.com/troglobit/mg/releases/download/v$package_version/mg-$package_version.tar.gz}
: ${package_source_hash:=sha256:537126417630c0981ff21eb1a6ee5a657d5007a5e9041b145827e825cce45ef5}
: ${package_description:=Small text editor for the terminal, with the keys of Emacs.}
: ${package_license:=Unlicense AND BSD-2-Clause AND BSD-3-Clause AND ISC}
: ${package_cpe:=none}

prepare() {
    # configure looks for a curses library by its narrow name, and ncurses has the wide one alone,
    # which the link gets under that name from the build directory.
    mkdir -pv narrow
    ln -sfv ${sysroot:-}$prefix/lib/libncursesw.so narrow/libncurses.so

    # Left out are the commands that run programs which the systems lack: a compiler, ctags,
    # cscope and git.
    LDFLAGS="$LDFLAGS -L$PWD/narrow" $package_source_dir/configure \
        ${host:+--host=$host} \
        ${build:+--build=$build} \
        ${prefix:+--prefix=$prefix} \
        --sysconfdir=/etc \
        --disable-compile \
        --disable-ctags \
        --disable-cscope \
        --disable-vc
}

build() {
    make
}

install() {
    make install DESTDIR=$package_install_dir
    move_to_docs_component
}
