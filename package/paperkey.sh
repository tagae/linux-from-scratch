: ${package_version:=1.6}
: ${package_source:=https://www.jabberwocky.com/software/paperkey/paperkey-$package_version.tar.gz}
: ${package_source_hash:=sha256:a245fd13271a8d2afa03dde979af3a29eb3d4ebb1fbcad4a9b52cf67a27d05f7}
: ${package_description:=OpenPGP secret keys as text for paper.}
# The program's own licence, and that of the parts of Gnulib that it holds.
: ${package_license:=GPL-2.0-or-later AND GPL-3.0-or-later}
: ${package_cpe:=none}

prepare() {
    case $package_component in
        paperkey)
            $package_source_dir/configure \
                ${host:+--host=$host} \
                ${build:+--build=$build} \
                ${prefix:+--prefix=$prefix}
            ;;
        *)
            default_prepare
            ;;
    esac
}

build() {
    case $package_component in
        paperkey)
            make
            ;;
        *)
            default_build
            ;;
    esac
}

install() {
    case $package_component in
        paperkey)
            make install DESTDIR=$package_install_dir
            move_to_docs_component
            ;;
        *)
            default_install
            ;;
    esac
}
