: ${package_version:=2.8.9}
: ${package_source:=https://www.kernel.org/pub/linux/utils/cryptsetup/v${package_version%.*}/cryptsetup-$package_version.tar.xz}
: ${package_source_hash:=sha256:8667085a4f59174928948b501b4a2a68f7f1cce1cfe46170b8f40fa6534742b3}
: ${package_description:=Setup of encrypted block devices, such as those of LUKS.}
: ${package_license:=GPL-2.0-or-later AND LGPL-2.1-or-later AND LGPL-2.1-or-later WITH cryptsetup-OpenSSL-exception}
: ${package_cpe:=a:cryptsetup_project:cryptsetup:$package_version}

prepare() {
    case $package_component in
        cryptsetup)
            meson_prepare

            # cryptsetup alone, with libcrypto, which also does Argon2, and the tokens of other
            # programs, such as systemd's for FIDO2 keys: neither dm-verity nor dm-integrity, and no
            # token of SSH. The manual pages are those that the release ships, as making them anew
            # takes Asciidoctor. The directory of the tmpfiles.d is named, as meson would otherwise
            # ask the sysroot's systemd for it, which is built later.
            env PKG_CONFIG_FDO_SYSROOT_RULES=1 meson setup $package_source_dir \
                ${host:+--cross-file cross.ini} \
                ${prefix:+--prefix=$prefix} \
                --libdir=lib \
                --buildtype=release \
                -Dcrypto-backend=openssl \
                -Dasciidoc=disabled \
                -Dnls=false \
                -Dssh-token=false \
                -Dveritysetup=false \
                -Dintegritysetup=false \
                -Dtmpfilesdir=$prefix/lib/tmpfiles.d
            ;;
        *)
            default_prepare
            ;;
    esac
}

build() {
    case $package_component in
        cryptsetup)
            ninja
            ;;
        *)
            default_build
            ;;
    esac
}

install() {
    case $package_component in
        cryptsetup)
            DESTDIR=$package_install_dir ninja install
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
