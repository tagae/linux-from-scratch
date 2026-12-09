: ${package_version:=1.7.4}
: ${package_source:=https://github.com/linux-pam/linux-pam/releases/download/v$package_version/Linux-PAM-$package_version.tar.xz}
: ${package_source_hash:=sha256:c343f85891c6fbdd039599612a63144a4c6ebc1b74cad7cfd1e49315d67c0ab2}
: ${package_description:=Pluggable authentication modules, which programs ask who an account is and what it may do.}
: ${package_license:=BSD-3-Clause OR GPL-2.0-or-later}
: ${package_cpe:=a:linux-pam:linux-pam:$package_version}

package_source_dir=$source_dir/Linux-PAM-$package_version

# The patch leaves the build the four modules that the login stack asks for: the others, with their
# configuration, helpers, units and pages, are not made. They are upstream's, built with what the
# system has: pam_unix with libxcrypt, and the others with the C library alone. The libraries that
# would add features (audit, SELinux, NIS, a user database, libeconf) are off, and so are the
# translations.
readonly package_patches="modules.patch"

# The manual pages are DocBook 5: xmllint checks each against its schema and xsltproc makes it with
# the stylesheets of its namespace, which the build looks for at web addresses. A catalog of the
# recipe maps those two to the tools' copies. The HTML, PDF and text versions of the guides are not
# made, as the build leaves out what has no stylesheet in the catalog.
# logind support (of pam_issue, pam_limits and pam_timestamp) would need libsystemd, which links
# this library: systemd's own module, pam_systemd, is built with systemd.
# Probing getlogin() needs a program that runs, which a cross build cannot do. glibc's honours no
# LOGNAME, so it is safe to use.
prepare() {
    case $package_component in
        linux-pam)
            meson_prepare

            : ${man:=no}

            local docbook=file://$LFS_TOOL_DIR/usr/share/xml/docbook
            cat > catalog.xml <<EOF
<?xml version="1.0"?>
<catalog xmlns="urn:oasis:names:tc:entity:xmlns:xml:catalog">
  <uri name="http://docbook.org/xml/5.0/rng/docbookxi.rng"
       uri="$docbook/docbook5/rng/docbookxi.rng"/>
  <uri name="http://docbook.sourceforge.net/release/xsl-ns/current/manpages/profile-docbook.xsl"
       uri="$docbook/xsl-ns/manpages/profile-docbook.xsl"/>
</catalog>
EOF

            env XML_CATALOG_FILES=$PWD/catalog.xml meson setup $package_source_dir \
                --cross-file cross.ini \
                ${prefix:+--prefix=$prefix} \
                --libdir=lib \
                --sysconfdir=/etc \
                --localstatedir=/var \
                --buildtype=release \
                -Ddocs=$([ $man = yes ] && echo auto || echo disabled) \
                -Dxml-catalog=$PWD/catalog.xml \
                -Di18n=disabled \
                -Dexamples=false \
                -Daudit=disabled \
                -Deconf=disabled \
                -Dselinux=disabled \
                -Dnis=disabled \
                -Dpwaccess=disabled \
                -Dpam_userdb=disabled \
                -Dlogind=disabled \
                -Delogind=disabled \
                -Dgetlogin=enabled \
                -Dpam_unix-try-getspnam=true
            ;;
        *)
            default_prepare
            ;;
    esac
}

build() {
    case $package_component in
        linux-pam)
            env XML_CATALOG_FILES=$PWD/catalog.xml ninja
            ;;
        *)
            default_build
            ;;
    esac
}

install() {
    case $package_component in
        linux-pam)
            env XML_CATALOG_FILES=$PWD/catalog.xml DESTDIR=$package_install_dir ninja install
            # Meson leaves the pages out, without an error, where it finds no tool for them.
            [ "${man:-no}" != yes ] || [ -e $package_install_dir$prefix/share/man/man5/pam.conf.5 ]

            # Nothing uses the client library libpamc, nor the helper of pam_unix, which reads
            # /etc/shadow itself: only root authenticates, and no program is setuid.
            rm -v $package_install_dir$prefix/lib/libpamc.so* \
                $package_install_dir$prefix/lib/pkgconfig/pamc.pc \
                $package_install_dir$prefix/include/security/pam_client.h \
                $package_install_dir$prefix/sbin/unix_chkpwd
            rm -fv $package_install_dir$prefix/share/man/man8/unix_chkpwd.8
            find $package_install_dir -type d -empty -delete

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
