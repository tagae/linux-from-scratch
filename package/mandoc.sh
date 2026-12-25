: ${package_version:=1.14.6}
: ${package_source:=https://mandoc.bsd.lv/snapshots/mandoc-$package_version.tar.gz}
: ${package_source_hash:=sha256:8bf0d570f01e70a6e124884088870cbed7537f36328d512909eb10cd53179d9c}
: ${package_description:=Manual page compiler and viewer (man, apropos, whatis).}
: ${package_license:=ISC AND BSD-2-Clause AND BSD-3-Clause}
: ${package_cpe:=a:mandoc_project:mandoc:$package_version}

# mandoc builds in its source tree, with a configure script that runs the test programs it compiles,
# which cannot work for another architecture than the build machine's. It takes every result as
# given in configure.local instead, here those of glibc: what the tests find, apart from glibc's
# lack of BSD-only functions (their compatibility versions are built), is what the platform has.
prepare() {
    case $package_component in
        mandoc)
            # The pager that man runs, unless MANPAGER or PAGER names one: less, which man hands the
            # page's tags to (its `:t` jumps to where a term is defined), or else more.
            : ${less:=no}
            local pager=more less_t=0
            if [ $less = yes ]; then
                pager=less less_t=1
            fi

            cp -Rp $package_source_dir/. .
            cat > configure.local <<EOF
CC=${host:+$host-}gcc
AR=${host:+$host-}ar
CFLAGS="${CFLAGS:-}"
LDFLAGS="${LDFLAGS:-}"
PREFIX=$prefix
MANDIR=$prefix/share/man
MANPATH_DEFAULT=$prefix/share/man
MANPATH_BASE=$prefix/share/man
OSENUM=MANDOC_OS_OTHER
BINM_PAGER=$pager
HAVE_LESS_T=$less_t

# Dynamic linking, and wide characters, to write UTF-8 in a UTF-8 locale. configure would look for
# that locale on the build machine.
HAVE_STATIC=0
HAVE_WCHAR=1
UTF8_LOCALE=C.UTF-8
HAVE_WFLAG=0
NEED_GNU_SOURCE=1

HAVE_ATTRIBUTE=1
HAVE_CMSG=1
HAVE_DIRENT_NAMLEN=0
HAVE_EFTYPE=0
HAVE_ENDIAN=1
HAVE_ERR=1
HAVE_FTS=1
HAVE_GETLINE=1
HAVE_GETSUBOPT=1
HAVE_ISBLANK=1
HAVE_MKDTEMP=1
HAVE_MKSTEMPS=1
HAVE_NANOSLEEP=1
HAVE_NTOHL=1
HAVE_O_DIRECTORY=1
HAVE_OHASH=0
HAVE_PATH_MAX=1
HAVE_PLEDGE=0
HAVE_PROGNAME=0
HAVE_REALLOCARRAY=1
HAVE_RECALLOCARRAY=0
HAVE_RECVMSG=1
HAVE_REWB_BSD=0
HAVE_REWB_SYSV=1
HAVE_SANDBOX_INIT=0
HAVE_STRCASESTR=1
HAVE_STRINGLIST=0
HAVE_STRLCAT=1
HAVE_STRLCPY=1
HAVE_STRNDUP=1
HAVE_STRPTIME=1
HAVE_STRSEP=1
HAVE_STRTONUM=0
HAVE_SYS_ENDIAN=0
HAVE_VASPRINTF=1
EOF
            ./configure
            ;;
        *)
            default_prepare
            ;;
    esac
}

build() {
    case $package_component in
        mandoc)
            make
            ;;
        *)
            default_build
            ;;
    esac
}

install() {
    case $package_component in
        mandoc)
            make install DESTDIR=$package_install_dir
            move_to_docs_component
            ;;
        *)
            default_install
            ;;
    esac
}
