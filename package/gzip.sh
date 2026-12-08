: ${package_version:=1.14}
: ${package_source:=https://ftp.gnu.org/gnu/gzip/gzip-$package_version.tar.xz}
: ${package_source_hash:=sha256:01a7b881bd220bfdf615f97b8718f80bdfd3f6add385b993dcf6efd14e8c0ac6}
: ${package_description:=GNU compression utility.}
: ${package_license:=GPL-3.0-or-later}

prepare() {
    # zless and zmore, which page through compressed files with less and more. configure would
    # install them where it finds those on the build machine.
    : ${zless:=no} ${zmore:=no}

    # In a cross build, the grep that zgrep runs is the platform's, not the build machine's that
    # configure would find.
    $package_source_dir/configure \
        ${host:+--host=$host} \
        ${build:+--build=$build} \
        ${prefix:+--prefix=$prefix} \
        ${host:+ac_cv_path_GREP=$prefix/bin/grep} \
        ac_cv_prog_LESS=$([ $zless = no ] || echo less) \
        ac_cv_prog_MORE=$([ $zmore = no ] || echo more)
}

build() {
    make
}

install() {
    make install DESTDIR=$package_install_dir
    # The index of the Info pages is made once they are all in (lfs_system_index_documentation).
    rm -fv $package_install_dir$prefix/share/info/dir
    move_to_docs_component
}
