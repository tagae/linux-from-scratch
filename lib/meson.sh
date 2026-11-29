# Meson Packages
# --------------
#
# Helpers for the recipes of packages that are built with meson.

# Prepares the build directory, the current one, for `meson setup`, with the cross file if the
# package is built for the platform. A build directory that meson configured earlier keeps its
# options and compilers (setup leaves it alone, and ninja regenerates it with the old ones), so setup
# starts from an empty one.
meson_prepare() {
    find . -mindepth 1 -delete
    [ -z "${host:-}" ] || meson_cross_file
}

# Writes the file that tells meson how to cross-compile for the platform, into the build directory.
# Its pkg-config sees the sysroot only, like that of the other packages.
meson_cross_file() {
    cat > cross.ini <<EOF
[host_machine]
system = 'linux'
cpu_family = '$target_arch'
cpu = '$target_arch'
endian = 'little'

[binaries]
c = '$host-gcc'
cpp = '$host-g++'
ar = '$host-ar'
strip = '$host-strip'
pkg-config = 'pkg-config'

[properties]
sys_root = '$sysroot'
pkg_config_libdir = ['$sysroot/usr/lib/pkgconfig', '$sysroot/usr/share/pkgconfig']
EOF
}
