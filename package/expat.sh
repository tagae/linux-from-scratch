: ${package_version:=2.11.0}
: ${package_source:=https://github.com/libexpat/libexpat/releases/download/R_$(echo $package_version | tr . _)/expat-$package_version.tar.xz}
: ${package_source_hash:=sha256:61e7614b602201c28a189dafee78f5bceaee192bbde46a930752ff09cf5542fa}
: ${package_description:=Stream-oriented XML parser library.}
: ${package_license:=MIT}
: ${package_cpe:=a:libexpat_project:libexpat:$package_version}

prepare() {
    case $package_component in
        expat)
            # Only the library: not xmlwf, the examples or the tests, nor the manual page that
            # docbook makes for xmlwf.
            $package_source_dir/configure \
                ${host:+--host=$host} \
                ${build:+--build=$build} \
                ${prefix:+--prefix=$prefix} \
                ${sysroot:+--with-sysroot=$sysroot} \
                --disable-static \
                --without-xmlwf \
                --without-examples \
                --without-tests \
                --without-docbook
            ;;
        *)
            default_prepare
            ;;
    esac
}

build() {
    case $package_component in
        expat)
            make
            ;;
        *)
            default_build
            ;;
    esac
}

install() {
    case $package_component in
        expat)
            make install DESTDIR=$package_install_dir
            move_to_dev_component usr/lib/cmake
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
