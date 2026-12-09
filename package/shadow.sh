: ${package_version:=4.20.2}
: ${package_source:=https://github.com/shadow-maint/shadow/releases/download/$package_version/shadow-$package_version.tar.xz}
: ${package_source_hash:=sha256:b89f432b75ae55a2d852b446d0365484795fdf533ab97d550e325fa15594a224}
: ${package_description:=Login and user account management tools.}
: ${package_license:=BSD-3-Clause AND BSD-2-Clause AND GPL-2.0-or-later AND Unlicense}
: ${package_cpe:=a:debian:shadow:$package_version}

: ${prefix:=/usr}

# configure resets exec_prefix to "" under /usr, which would put login, nologin and libsubid in
# /bin, /sbin and /lib, so the directories derived from it are passed explicitly.
# logind support would need libsystemd, which is built after this package.
# New passwords are hashed with yescrypt, rather than with shadow's default, DES.
# The system has no mail delivery, so login does not check for mail.
# glibc has no nscd, whose caches the account tools would flush.
# PAM, where a system has it, authenticates logins: the programs ask it through the configuration
# that the system's /etc/pam.d holds, and the samples that shadow installs, which are for another
# distribution's modules, are left out. Without it, login checks the password itself.
# Unless a system says otherwise, root is its only account: no program is setuid, and there are no
# subordinate ids, which serve user namespaces.
# The manual pages are made from their sources, for this configuration: the ready-made ones of the
# release leave out yescrypt. configure looks for DocBook in the build machine's XML catalog unless
# told the tools'.
prepare() {
    case $package_component in
        shadow)
            : ${subordinate_ids:=no} ${man:=no} ${pam:=no}

            $package_source_dir/configure \
                ${host:+--host=$host} \
                ${build:+--build=$build} \
                --prefix=$prefix \
                --bindir=$prefix/bin \
                --sbindir=$prefix/sbin \
                --libdir=$prefix/lib \
                --sysconfdir=/etc \
                ${nls:+--enable-nls=$nls} \
                --disable-static \
                --disable-logind \
                --$([ $pam = yes ] && echo with || echo without)-libpam \
                --without-nscd \
                --without-libbsd \
                --with-group-name-max-length=32 \
                --with-yescrypt \
                --enable-man=$man \
                --with-xml-catalog=$LFS_TOOL_DIR/etc/xml/catalog \
                ${subordinate_ids:+--enable-subordinate-ids=$subordinate_ids}
            ;;
        *)
            default_prepare
            ;;
    esac
}

build() {
    case $package_component in
        shadow)
            make
            ;;
        *)
            default_build
            ;;
    esac
}

install() {
    case $package_component in
        shadow)
            : ${suidperms:=0755}

            make install DESTDIR=$package_install_dir suidperms=$suidperms
            rm -rfv $package_install_dir/etc/pam.d
            # root has no password unless the build sets one, and logs in all the same.
            sed -i -e 's/^#ENCRYPT_METHOD .*/ENCRYPT_METHOD YESCRYPT/' \
                -e 's/^MAIL_CHECK_ENAB[[:space:]].*/MAIL_CHECK_ENAB no/' \
                -e 's/^PREVENT_NO_AUTH[[:space:]].*/PREVENT_NO_AUTH no/' $package_install_dir/etc/login.defs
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
