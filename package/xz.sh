: ${package_version:=5.8.5}
: ${package_source:=https://github.com/tukaani-project/xz/releases/download/v$package_version/xz-$package_version.tar.xz}
: ${package_source_hash:=sha256:753b33d20371fc0765e202763ef7771000b255fcb0b73951cf8c2baa86be47d2}
: ${package_description:=XZ and LZMA compression utilities and library.}
: ${package_license:=0BSD AND GPL-2.0-or-later}
: ${package_cpe:=a:tukaani:xz:$package_version}

prepare() {
    case $package_component in
        xz)
            $package_source_dir/configure \
                ${host:+--host=$host} \
                ${build:+--build=$build} \
                ${prefix:+--prefix=$prefix} \
                ${nls:+--enable-nls=$nls}
            ;;
        *)
            default_prepare
            ;;
    esac
}

build() {
    case $package_component in
        xz)
            make
            ;;
        *)
            default_build
            ;;
    esac
}

install() {
    case $package_component in
        xz)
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
