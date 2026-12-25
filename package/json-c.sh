: ${package_version:=0.19}
: ${package_source:=https://s3.amazonaws.com/json-c_releases/releases/json-c-$package_version.tar.gz}
: ${package_source_hash:=sha256:37ad0249902e301bd9052bf712e511fcc6acff4ecaad4b5900aad9ce564e26de}
: ${package_description:=JSON library.}
: ${package_license:=MIT}
# The NVD has entries under both names.
: ${package_cpe:=a:json-c:json-c:$package_version a:json-c_project:json-c:$package_version}

prepare() {
    case $package_component in
        json-c)
            ${host:+cmake_toolchain_file}

            # A warning of a compiler newer than the release does not fail the build.
            cmake $package_source_dir \
                ${host:+-DCMAKE_TOOLCHAIN_FILE=$PWD/toolchain.cmake} \
                ${prefix:+-DCMAKE_INSTALL_PREFIX=$prefix} \
                -DCMAKE_INSTALL_LIBDIR=lib \
                -DCMAKE_BUILD_TYPE=Release \
                -DBUILD_SHARED_LIBS=ON \
                -DBUILD_STATIC_LIBS=OFF \
                -DBUILD_APPS=OFF \
                -DBUILD_TESTING=OFF \
                -DDISABLE_WERROR=ON
            ;;
        *)
            default_prepare
            ;;
    esac
}

build() {
    case $package_component in
        json-c)
            cmake --build .
            ;;
        *)
            default_build
            ;;
    esac
}

install() {
    case $package_component in
        json-c)
            DESTDIR=$package_install_dir cmake --install .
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
