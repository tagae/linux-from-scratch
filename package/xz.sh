: ${package_version:=5.8.3}
: ${package_source:=https://github.com/tukaani-project/xz/releases/download/v$package_version/xz-$package_version.tar.xz}
: ${package_source_hash:=sha256:fff1ffcf2b0da84d308a14de513a1aa23d4e9aa3464d17e64b9714bfdd0bbfb6}
: ${package_description:=XZ and LZMA compression utilities and library.}
: ${package_license:=0BSD AND GPL-2.0-or-later}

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
            # xzless and lzless run less, which the systems lack.
            rm -fv $package_install_dir$prefix/bin/xzless $package_install_dir$prefix/bin/lzless \
                $package_install_dir$prefix/share/man/man1/xzless.1 \
                $package_install_dir$prefix/share/man/man1/lzless.1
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
