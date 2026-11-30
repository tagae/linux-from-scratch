: ${package_version:=4.1.1}
: ${package_source:=https://github.com/fukuchi/libqrencode/archive/refs/tags/v$package_version/qrencode-$package_version.tar.gz}
: ${package_source_hash:=sha256:5385bc1b8c2f20f3b91d258bf8ccc8cf62023935df2d2676b5b67049f31a049c}
: ${package_description:=Library and program that make QR codes.}
: ${package_license:=LGPL-2.1-or-later}
: ${package_cpe:=a:qrencode_project:qrencode:$package_version}

# The archive of a tag names its directory after the repository.
package_source_dir=$source_dir/libqrencode-$package_version

prepare() {
    case $package_component in
        qrencode)
            ${host:+cmake_toolchain_file}

            # Without libpng, which only the PNG format of the program takes: it writes SVG, EPS
            # and text without it. The project declares a CMake older than any that CMake still
            # accepts.
            cmake $package_source_dir \
                ${host:+-DCMAKE_TOOLCHAIN_FILE=$PWD/toolchain.cmake} \
                ${prefix:+-DCMAKE_INSTALL_PREFIX=$prefix} \
                -DCMAKE_INSTALL_LIBDIR=lib \
                -DCMAKE_BUILD_TYPE=Release \
                -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
                -DBUILD_SHARED_LIBS=ON \
                -DWITHOUT_PNG=ON
            ;;
        *)
            default_prepare
            ;;
    esac
}

build() {
    case $package_component in
        qrencode)
            cmake --build .
            ;;
        *)
            default_build
            ;;
    esac
}

install() {
    case $package_component in
        qrencode)
            DESTDIR=$package_install_dir cmake --install .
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
