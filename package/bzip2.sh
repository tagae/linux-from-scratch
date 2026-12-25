: ${package_version:=1.0.8}
: ${package_source:=https://www.sourceware.org/pub/bzip2/bzip2-$package_version.tar.gz}
: ${package_source_hash:=sha256:ab5a03176ee106d3f0fa90e381da478ddae405918153cca248e682cd0c4a2269}
: ${package_description:=Block-sorting file compressor.}
: ${package_license:=bzip2-1.0.6}
: ${package_cpe:=a:bzip:bzip2:$package_version}

prepare() {
    case $package_component in
        bzip2)
            # The Makefiles only build in the source tree, so build from a copy of it.
            cp -Rp $package_source_dir/. .
            ;;
        *)
            default_prepare
            ;;
    esac
}

build() {
    case $package_component in
        bzip2)
            # The Makefiles hardcode CC, AR, RANLIB and LDFLAGS (the one linking bzip2-shared uses
            # no LDFLAGS), and a cross build exports none of them.
            local cc="${CC:-${host:+$host-}gcc} ${LDFLAGS:-}"
            local ar="${AR:-${host:+$host-}ar}" ranlib="${RANLIB:-${host:+$host-}ranlib}"

            # The shared library and the program linked against it (bzip2-shared), then the rest,
            # without the test, which runs what it built.
            # Both builds write the same objects, position-independent in the first alone. They set
            # CFLAGS themselves, with the large files, in place of those of the environment.
            local flags="${CFLAGS:--O2} -D_FILE_OFFSET_BITS=64"
            make -f Makefile-libbz2_so CC="$cc" CFLAGS="$flags -fPIC"
            make clean
            make CC="$cc" CFLAGS="$flags" AR="$ar" RANLIB="$ranlib" libbz2.a bzip2 bzip2recover
            ;;
        *)
            default_build
            ;;
    esac
}

install() {
    case $package_component in
        bzip2)
            make install PREFIX=$package_install_dir$prefix

            # As LFS does: the programs link the shared library rather than the static one.
            cp -av libbz2.so.* $package_install_dir$prefix/lib/
            # The name that the linker looks for, for the dev component.
            ln -sfv libbz2.so.$package_version $package_install_dir$prefix/lib/libbz2.so
            cp -v bzip2-shared $package_install_dir$prefix/bin/bzip2
            ln -sfv bzip2 $package_install_dir$prefix/bin/bunzip2
            ln -sfv bzip2 $package_install_dir$prefix/bin/bzcat
            # The Makefile links the other scripts to the one that they run by the path that it
            # installs to, the staging directory's.
            for script in bzcmp:bzdiff bzegrep:bzgrep bzfgrep:bzgrep bzless:bzmore; do
                ln -sfv ${script#*:} $package_install_dir$prefix/bin/${script%:*}
            done
            rm -fv $package_install_dir$prefix/lib/libbz2.a

            # The Makefile puts the manual pages in $PREFIX/man.
            mkdir -pv $package_install_dir$prefix/share
            mv -v $package_install_dir$prefix/man $package_install_dir$prefix/share/man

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
