: ${package_version:=1.4}
: ${package_source:=https://github.com/madler/zlib/releases/download/v$package_version/zlib-$package_version.tar.xz}
: ${package_source_hash:=sha256:4f11c512053d7bab8d9e9b89bde3575add3e4c50a383b42ef6cb837035fc5a7c}
: ${package_description:=Deflate compression library.}
: ${package_license:=Zlib}
: ${package_cpe:=a:zlib:zlib:$package_version}

prepare() {
    case $package_component in
        zlib)
            # The toolchain for the platform is named by CHOST.
            env ${host:+CHOST=$host} $package_source_dir/configure ${prefix:+--prefix=$prefix}
            ;;
        *)
            default_prepare
            ;;
    esac
}

build() {
    case $package_component in
        zlib)
            make
            ;;
        *)
            default_build
            ;;
    esac
}

install() {
    case $package_component in
        zlib)
            make install DESTDIR=$package_install_dir
            rm -fv $package_install_dir/$prefix/lib/libz.a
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
