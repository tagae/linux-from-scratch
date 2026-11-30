: ${package_version:=10.6p2}
: ${package_source:=https://cdn.openbsd.org/pub/OpenBSD/OpenSSH/portable/openssh-$package_version.tar.gz}
: ${package_source_hash:=sha256:9ae44872090cf2f06b3cf9ff147e7f16f309671340763ed2f99248398ae29d5b}
: ${package_description:=SSH key and certificate tool of OpenSSH.}
: ${package_license:=SSH-OpenSSH AND ssh-keyscan AND snprintf AND BSD-2-Clause AND BSD-3-Clause AND ISC AND MIT AND X11-distribute-modifications-variant AND HPND AND LicenseRef-OpenSSH-Public-Domain}
: ${package_cpe:=a:openbsd:openssh:$package_version}

prepare() {
    case $package_component in
        openssh)
            # ssh-keygen alone is built, which makes keys and signs SSH certificates with
            # libcrypto: without zlib, which only the network programs compress with, and without
            # keys on smart cards or security keys. Without a type, configure picks the format of
            # the manual page by what the build machine has.
            $package_source_dir/configure \
                ${host:+--host=$host} \
                ${build:+--build=$build} \
                ${prefix:+--prefix=$prefix} \
                --sysconfdir=/etc/ssh \
                --without-zlib \
                --disable-pkcs11 \
                --disable-security-key \
                --with-mantype=doc
            ;;
        *)
            default_prepare
            ;;
    esac
}

build() {
    case $package_component in
        openssh)
            make ssh-keygen ssh-keygen.1.out
            ;;
        *)
            default_build
            ;;
    esac
}

install() {
    case $package_component in
        openssh)
            # OpenSSH has no target that installs one program alone.
            command install -v -D -m755 ssh-keygen $package_install_dir$prefix/bin/ssh-keygen
            command install -v -D -m644 ssh-keygen.1.out \
                $package_install_dir$prefix/share/man/man1/ssh-keygen.1
            move_to_docs_component
            ;;
        *)
            default_install
            ;;
    esac
}
