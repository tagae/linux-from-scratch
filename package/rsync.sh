: ${package_version:=3.5.2}
: ${package_source:=https://download.samba.org/pub/rsync/src/rsync-$package_version.tar.gz}
: ${package_source_hash:=sha256:a10d591825251e070f74c98df3daad195def4ed81b4a2de16169026aea33f6c8}
: ${package_description:=Fast incremental file transfer.}
: ${package_license:=GPL-3.0-or-later}

prepare() {
    # The bundled popt and zlib, unless the caller has the libraries. The checksums and the
    # compression that openssl, xxhash, zstd and lz4 add are for faster transfers over a network,
    # and the internationalised domain names that idn adds are for naming remote hosts: no caller has
    # either, as they copy files on one machine.
    : ${popt:=no} ${zlib:=no}

    $package_source_dir/configure \
        ${host:+--host=$host} \
        ${build:+--build=$build} \
        ${prefix:+--prefix=$prefix} \
        --with-included-popt=$([ $popt = yes ] && echo no || echo yes) \
        --with-included-zlib=$([ $zlib = yes ] && echo no || echo yes) \
        --disable-md2man \
        --disable-openssl \
        --disable-xxhash \
        --disable-zstd \
        --disable-lz4 \
        --disable-idn
}

build() {
    make
}

install() {
    make install DESTDIR=$package_install_dir
    # rsync-ssl runs rsync over TLS, to a remote host.
    rm -v $package_install_dir$prefix/bin/rsync-ssl $package_install_dir$prefix/share/man/man1/rsync-ssl.1
    move_to_docs_component
}
