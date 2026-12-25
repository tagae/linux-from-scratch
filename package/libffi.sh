: ${package_version:=3.8.3}
: ${package_source:=https://github.com/libffi/libffi/releases/download/v$package_version/libffi-$package_version.tar.gz}
: ${package_source_hash:=sha256:ec4eced49619165c5a18a66b00a0a501250e74eb1b0e7b6547c8beabf95a98e2}
: ${package_description:=Library to call functions whose interface is known at run time.}
: ${package_license:=MIT}
: ${package_cpe:=a:libffi_project:libffi:$package_version}

prepare() {
    case $package_component in
        libffi)
            # The library goes in lib, not in the multilib directory that the compiler names.
            $package_source_dir/configure \
                ${host:+--host=$host} \
                ${build:+--build=$build} \
                ${prefix:+--prefix=$prefix} \
                ${sysroot:+--with-sysroot=$sysroot} \
                --libdir=$prefix/lib \
                --disable-multi-os-directory \
                --disable-static
            ;;
        *)
            default_prepare
            ;;
    esac
}

build() {
    case $package_component in
        libffi)
            make
            ;;
        *)
            default_build
            ;;
    esac
}

install() {
    case $package_component in
        libffi)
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
