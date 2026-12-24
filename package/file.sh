: ${package_version:=5.48}
: ${package_source:=https://astron.com/pub/file/file-$package_version.tar.gz}
: ${package_source_hash:=sha256:ed14656883b23a364b4057c05595d93252da9bc473d30106519519d0da141283}
: ${package_description:=File type identification.}
: ${package_license:=BSD-2-Clause}
: ${package_cpe:=a:file_project:file:$package_version}
readonly package_patches="nofork.patch"

prepare() {
    case $package_component in
        file)
            # The libraries that look into compressed files, and the one that filters the system
            # calls of `file` as it reads them. The kernel's Landlock, which `file` also restricts
            # itself with where there is one, needs no library.
            : ${zlib:=no} ${bzlib:=no} ${xzlib:=no} ${seccomp:=no}

            # The formats of magic files are in section 5 of the manual, as Linux numbers it.
            $package_source_dir/configure \
                ${host:+--host=$host} \
                ${build:+--build=$build} \
                ${prefix:+--prefix=$prefix} \
                --enable-fsect-man5 \
                --enable-zlib=$zlib \
                --enable-bzlib=$bzlib \
                --enable-xzlib=$xzlib \
                --enable-libseccomp=$seccomp \
                --disable-zstdlib \
                --disable-lzlib \
                --disable-lrziplib
            ;;
        *)
            default_prepare
            ;;
    esac
}

build() {
    case $package_component in
        file)
            # A cross build compiles the magic database with the `file` of the build machine, of the
            # same version.
            make
            ;;
        *)
            default_build
            ;;
    esac
}

install() {
    case $package_component in
        file)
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
