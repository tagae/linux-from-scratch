: ${package_version:=1.4.5}
: ${package_source:=https://github.com/exfatprogs/exfatprogs/releases/download/$package_version/exfatprogs-$package_version.tar.gz}
: ${package_source_hash:=sha256:51b7e06691c583a35f5cc51a346843ffe3a68324dbe1c8beeaa34ac1d61dba81}
: ${package_description:=Utilities for the exFAT file system.}
: ${package_license:=GPL-2.0-or-later}
: ${package_cpe:=a:namjaejeon:exfatprogs:$package_version}

prepare() {
    # libblkid, which mkfs.exfat asks about the device, is util-linux's.
    $package_source_dir/configure \
        ${host:+--host=$host} \
        ${build:+--build=$build} \
        ${prefix:+--prefix=$prefix}
}

build() {
    make
}

install() {
    make install DESTDIR=$package_install_dir
    # The script that makes an upcase table from text needs xxd, which the systems lack.
    rm -v $package_install_dir$prefix/libexec/exfat-uctbl2bin.sh
    find $package_install_dir -type d -empty -delete
    move_to_docs_component
}
