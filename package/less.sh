: ${package_version:=710}
: ${package_source:=https://www.greenwoodsoftware.com/less/less-$package_version.tar.gz}
: ${package_source_hash:=sha256:d1008fb78dcae1323ddab664bcb352a61f022b1b131bd8018548e021d975ec7a}
: ${package_description:=Terminal pager.}
: ${package_license:=GPL-3.0-or-later OR BSD-2-Clause}
: ${package_cpe:=a:gnu:less:$package_version}

prepare() {
    $package_source_dir/configure \
        ${host:+--host=$host} \
        ${build:+--build=$build} \
        ${prefix:+--prefix=$prefix} \
        --sysconfdir=/etc
}

build() {
    make
}

install() {
    make install DESTDIR=$package_install_dir
    move_to_docs_component
}
