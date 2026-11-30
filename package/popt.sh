: ${package_version:=1.19}
: ${package_source:=https://ftp.osuosl.org/pub/rpm/popt/releases/popt-1.x/popt-$package_version.tar.gz}
: ${package_source_hash:=sha256:c25a4838fc8e4c1c8aacb8bd620edb3084a3d63bf8987fdad3ca2758c63240f9}
: ${package_description:=Library that parses command line options.}
: ${package_license:=MIT}
: ${package_cpe:=a:popt_project:popt:$package_version}

prepare() {
    case $package_component in
        popt)
            $package_source_dir/configure \
                ${host:+--host=$host} \
                ${build:+--build=$build} \
                ${prefix:+--prefix=$prefix} \
                ${sysroot:+--with-sysroot=$sysroot} \
                --disable-static \
                --disable-nls
            ;;
        *)
            default_prepare
            ;;
    esac
}

build() {
    case $package_component in
        popt)
            make
            ;;
        *)
            default_build
            ;;
    esac
}

install() {
    case $package_component in
        popt)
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
