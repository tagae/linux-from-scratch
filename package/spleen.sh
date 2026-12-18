: ${package_version:=2.3.0}
: ${package_source:=https://github.com/fcambus/spleen/releases/download/$package_version/spleen-$package_version.tar.gz}
: ${package_source_hash:=sha256:7b5729aaa8378e9987eccdb98c644180a875dcc22ee7258d8be3791238b87a02}
: ${package_description:=Spleen, a font for the virtual terminals, in the sizes of 8x16, 12x24 and 16x32.}
: ${package_license:=BSD-2-Clause}
: ${package_cpe:=none}

# A font that is built already.
prepare() {
    :
}

build() {
    :
}

install() {
    case $package_component in
        spleen)
            mkdir -pv $package_install_dir/usr/share/consolefonts
            local size
            for size in 8x16 12x24 16x32; do
                cp -v $package_source_dir/spleen-$size.psfu $package_install_dir/usr/share/consolefonts/
            done
            ;;
        *)
            default_install
            ;;
    esac
}
