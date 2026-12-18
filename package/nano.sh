: ${package_version:=9.4}
: ${package_source:=https://www.nano-editor.org/dist/v${package_version%%.*}/nano-$package_version.tar.xz}
: ${package_source_hash:=sha256:f3b688f50d7458cd6cfcea1200a8dad7405fe92da7036200eb7ecf42480c99be}
: ${package_description:=Text editor for the terminal.}
: ${package_license:=GPL-3.0-or-later AND LGPL-2.1-or-later}
: ${package_cpe:=a:gnu:nano:$package_version}

prepare() {
    # libmagic, which configure would otherwise take where it finds it, only picks the syntax
    # coloring of files that neither their names nor their first lines tell. A cross build cannot
    # run configure's test of fcntl.h, which passes with glibc: guessing that it fails, gnulib puts
    # an open() of its own in the library's place, which does not compile.
    $package_source_dir/configure \
        ${host:+--host=$host} \
        ${build:+--build=$build} \
        ${prefix:+--prefix=$prefix} \
        --sysconfdir=/etc \
        --disable-nls \
        --disable-libmagic \
        ${host:+gl_cv_header_working_fcntl_h=yes}
}

build() {
    make
}

install() {
    make install DESTDIR=$package_install_dir
    move_to_docs_component
}
