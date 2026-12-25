: ${package_description:=Linux kernel.}
: ${package_license:=GPL-2.0-only WITH Linux-syscall-note}

case $platform in
    pi0)
        package_version=stable_20261127
        # The tag of the Pi's fork, and the version of the kernel it holds.
        package_cpe=o:linux:linux_kernel:6.18.65
        package_source=https://github.com/raspberrypi/linux/archive/refs/tags/$package_version/linux-$package_version.tar.gz
        package_source_hash=sha256:a763da73670e659df47b6345b2ade0021c3bcb550bd90c76037ce3277761e443
        ;;
    *)
        package_version=7.3.11
        package_cpe=o:linux:linux_kernel:$package_version
        package_source=https://www.kernel.org/pub/linux/kernel/v${package_version%%.*}.x/linux-$package_version.tar.xz
        package_source_hash=sha256:8113b22d40f3b971283e134e5c666b3ad7f3874d9c1e9bbc0356ca3ff6cfc65e
        ;;
esac

# Overrides of the platform's board file, for a platform that has one: a host-only USB controller,
# no SD write-protect switch, and the peripherals in the DMA ranges.
if [ -n "${dev_tree_blob:-}" ]; then
    : ${package_patches:=$(basename $dev_tree_blob .dtb).patch}
fi

# Where the kernel builds its image, whose name is also the make target for it.
case $kernel_arch in
    arm)    kernel_image=arch/arm/boot/zImage ;;
    arm64)  kernel_image=arch/arm64/boot/Image ;;
    x86_64) kernel_image=arch/x86/boot/bzImage ;;
    *)      bail "Unsupported kernel architecture '$kernel_arch'" ;;
esac

prepare() {
    case $package_component in
        linux)
            # A misspelled capability in a profile fails here.
            local capability
            for capability in ${capabilities:-}; do
                [ -f $package_files_dir/$capability.config ] \
                    || bail "Unknown kernel capability '$capability'"
            done

            # The layers that every system gets, and the capabilities listed in `capabilities`, each
            # with its part for the architecture (<capability>.<architecture>.config) and its part
            # for the platform (<capability>.<platform>.config) if it has them.
            {
                cat $package_files_dir/base.config \
                    $package_files_dir/$platform.config \
                    $package_files_dir/$kernel_arch.config
                for capability in ${capabilities:-}; do
                    cat $package_files_dir/$capability.config
                    [ ! -f $package_files_dir/$capability.$kernel_arch.config ] \
                        || cat $package_files_dir/$capability.$kernel_arch.config
                    [ ! -f $package_files_dir/$capability.$platform.config ] \
                        || cat $package_files_dir/$capability.$platform.config
                done
            } > $package_build_dir/$package_name.config
            _make_target KCONFIG_ALLCONFIG=$package_build_dir/$package_name.config allnoconfig
            _set_kernel_config LOCALVERSION "-$platform"
            _make_target olddefconfig
            _check_kernel_config
            ;;
        *)
            default_prepare
            ;;
    esac
}

build() {
    case $package_component in
        headers)
            _make_headers headers
            ;;
        linux)
            # Without module support, the kernel has no modules target.
            local targets="${kernel_image##*/} ${dev_tree_blob:-}"
            if _has_modules; then
                targets="$targets modules"
            fi
            _make_target $targets
            ;;
        *)
            default_build
            ;;
    esac
}

install() {
    case $package_component in
        headers)
            _make_headers INSTALL_HDR_PATH=$package_install_dir/usr headers_install
            ;;
        linux)
            if _has_modules; then
                # modules_install writes to lib/modules/, which no variable changes: the link sends
                # it to usr/lib.
                mkdir -p $package_install_dir/usr/lib
                ln -sfn usr/lib $package_install_dir/lib

                # modules_install runs depmod *if* it can find a depmod on PATH.
                _make_target INSTALL_MOD_PATH=$package_install_dir modules_install
                # The link to the build directory, which the system does not have.
                rm -v $package_install_dir/usr/lib/modules/*/build
            fi
            mkdir -pv $package_install_dir/boot
            cp -v $package_build_dir/$kernel_image \
               $package_install_dir/boot/kernel.img

            # The platform's own device tree, rather than those of every board of its SoC family,
            # next to the kernel, where the Raspberry Pi firmware looks for it.
            if [ -n "${dev_tree_blob:-}" ]; then
                cp -v $package_build_dir/${kernel_image%/*}/dts/$dev_tree_blob \
                   $package_install_dir/boot/
            fi

            # The files that the build read, as Kbuild records them: the source of each object and
            # the headers it includes. The image keeps the list out of itself, for the
            # vulnerability scan (check/kernel-vex), which takes a CVE in files that the build did
            # not read for one that this kernel does not have. The other files of the source follow,
            # marked with a dash, as a CVE can name files that this kernel's source does not have,
            # which says nothing of its code.
            local built=$package_build_dir/built-files
            mkdir -pv $package_install_dir/usr/share/lfs
            find $package_build_dir -name '.*.cmd' -exec awk '
                /^source_[^ ]* := \// { print $3; next }
                /^deps_[^ ]* := \\$/ { deps = 1; next }
                deps {
                    line = $0
                    sub(/^[ \t]+/, "", line)
                    more = (line ~ / \\$/)
                    sub(/ \\$/, "", line)
                    if (line ~ /^\//) print line
                    if (!more) deps = 0
                }' {} + | sed "s|^$package_source_dir/||" | grep -v '^/' \
                | sed ':a; s|[^/][^/]*/\.\./||; ta' | sort -u \
                > $built
            grep -qx init/main.c $built || bail "$package_name: no list of the files built"
            ( cd $package_source_dir && find . -type f | sed 's|^\./||' | sort ) \
                | comm -13 $built - | sed 's/^/- /' \
                | cat $built - > $package_install_dir/usr/share/lfs/kernel-files
            ;;
        *)
            default_install
            ;;
    esac
}

_make() {
    # No Rust: the configuration would otherwise record the version of whichever rustc the build
    # tools hold by then.
    make -C $package_source_dir O=$package_build_dir RUSTC=false "$@"
}

# The headers describe the kernel interface to the libc of the host.
_make_headers() {
    _make ${host:+ARCH=$kernel_arch} "$@"
}

# Builds for the platform's architecture.
_make_target() {
    _make ARCH=$kernel_arch ${target_triplet:+CROSS_COMPILE=$target_triplet-} "$@"
}

# Whether the configured kernel loads modules (the capability `modules`).
_has_modules() {
    grep -q '^CONFIG_MODULES=y' $package_build_dir/.config
}

# Fails if an option that the layers set is not in the configuration as they set it, which Kconfig
# drops without a word where the option does not exist, or lacks something that it depends on. An
# option set to a module may be built in, as where another selects it, and one set to n may be absent.
_check_kernel_config() {
    local option dropped=
    for option in $(sed -n 's/^\(CONFIG_[A-Za-z0-9_]*=[^[:space:]]*\).*/\1/p' \
        $package_build_dir/$package_name.config); do
        case $option in
            *=n) ! grep -q "^${option%=n}=" $package_build_dir/.config ;;
            *=m) grep -qx "${option%=m}=[ym]" $package_build_dir/.config ;;
            *)   grep -qxF "$option" $package_build_dir/.config ;;
        esac || dropped="$dropped $option"
    done
    [ -z "$dropped" ] || bail "The kernel's configuration drops:$dropped"
}

_set_kernel_config() {
    $package_source_dir/scripts/config --file $package_build_dir/.config --set-str "$1" "$2"
}
