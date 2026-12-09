: ${package_version:=6.8.2}
: ${package_source:=https://github.com/Duncaen/OpenDoas/releases/download/v$package_version/opendoas-$package_version.tar.xz}
: ${package_source_hash:=sha256:4e98828056d6266bd8f2c93e6ecf12a63a71dbfd70a5ea99ccd4ab6d0745adf0}
: ${package_description:=Runs as root the commands that its configuration permits (doas).}
: ${package_license:=ISC AND BSD-3-Clause}
: ${package_cpe:=a:opendoas_project:opendoas:$package_version}

prepare() {
    case $package_component in
        opendoas)
            # The configure script and the Makefile only work in the source tree, so build from a
            # copy of it. The script takes the compiler from CC. Without PAM, which logins use and
            # doas has no need of: a password, where the configuration asks for one, is that of
            # /etc/shadow.
            cp -Rp $package_source_dir/. .
            env ${host:+CC=$host-gcc} ./configure \
                ${host:+--host=$host} \
                ${build:+--build=$build} \
                ${prefix:+--prefix=$prefix} \
                --sysconfdir=/etc \
                --without-pam
            ;;
        *)
            default_prepare
            ;;
    esac
}

build() {
    case $package_component in
        opendoas)
            make ${host:+CC=$host-gcc}
            ;;
        *)
            default_build
            ;;
    esac
}

install() {
    case $package_component in
        opendoas)
            # doas is setuid, as it has to be: it runs what it permits as root. The build's own
            # user is given as its owner, as only root could give it to root; the archive records
            # every file as root's.
            make install DESTDIR=$package_install_dir BINOWN=$(id -u) BINGRP=$(id -g)
            move_to_docs_component
            ;;
        *)
            default_install
            ;;
    esac
}
