: ${package_version:=18.0.02}
: ${package_source:=https://ftp.gnu.org/gnu/unifont/unifont-$package_version/Unifont-APL8x16-$package_version.psf.gz}
: ${package_source_hash:=sha256:f6845bb729ac22845398925b93932469b32a25cf9450c071683808b7b8db6fd6}
: ${package_description:=The APL font of GNU Unifont, for the virtual terminals, in 8x16.}
: ${package_license:=OFL-1.1 OR GPL-2.0-or-later WITH Font-exception-2.0}
: ${package_cpe:=none}

# A font that is built already, in a file of its own, which setfont reads uncompressed only.
package_font_file=$LFS_DOWNLOAD_DIR/${package_source##*/}

fetch() {
    [ -f $package_font_file ] || fetch_url $package_source $LFS_DOWNLOAD_DIR $package_source_hash
    verify_hash $package_font_file $package_source_hash
}

install() {
    mkdir -pv $package_install_dir/usr/share/consolefonts
    gzip -dc $package_font_file > $package_install_dir/usr/share/consolefonts/Unifont-APL8x16.psf
}
