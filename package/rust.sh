: ${package_version:=1.97.1}
: ${package_description:=Rust compiler and package manager (Cargo), with the standard library for the platforms.}
: ${package_license:=MIT OR Apache-2.0}

# Compiling Rust takes a Rust compiler, so this one comes prebuilt by the Rust project, as a seed
# that stays on the build machine: rustc and cargo, the standard library for the build machine,
# where build scripts and procedural macros run, and the platform's, when the platform's target is
# another. The build machines pinned are aarch64 and x86_64.
case $(uname -m) in
    aarch64|arm64)
        rust_host=aarch64-unknown-linux-gnu
        rustc_hash=sha256:b344b81f0cd4c2246c7da8b197fe7a339d7dd02bb15cb69b2524115d9c75224c
        cargo_hash=sha256:8f70bcaccea5ba4db187c3fd4d64e24592b4e16af513497201f5909d61691dbe
        ;;
    x86_64)
        rust_host=x86_64-unknown-linux-gnu
        rustc_hash=sha256:9819d0a32d56bd339585319c80260e332779f5541fd66838ab7e016d6c814819
        cargo_hash=sha256:e1be5f5ff7f7f80ca506fb65770b759edbdc6d303781ed71c5de8ec8a8394779
        ;;
    *) bail "No Rust toolchain pinned for a $(uname -m) build machine" ;;
esac

# The platform's target, as Rust names it. The standard libraries pinned are those for glibc.
rust_target=$target_arch-unknown-$target_kernel-gnu${target_eabi:-}
rust_targets=$rust_host
[ $rust_target = $rust_host ] || rust_targets="$rust_targets $rust_target"

# Gets a distribution of the Rust project, whose archive holds a directory of its own name.
_get_dist() {
    get https://static.rust-lang.org/dist/$1.tar.xz $2 $source_dir/$1
}

fetch() {
    _get_dist rustc-$package_version-$rust_host $rustc_hash
    _get_dist cargo-$package_version-$rust_host $cargo_hash
    local target hash
    for target in $rust_targets; do
        case $target in
            aarch64-unknown-linux-gnu)
                hash=sha256:46aed8e63186350004d8ec6afca798811e6530b514352e5a8a26f3dc4939b3be ;;
            x86_64-unknown-linux-gnu)
                hash=sha256:1c1e704ae80126b7de34f72ea2825f7fd01736dec20732faed47374b95282fba ;;
            arm-unknown-linux-gnueabihf)
                hash=sha256:5b1a03e3f6b021b2bc288a98011e1174a527922dbf4ece64d299472cf87b9cac ;;
            *)
                bail "No Rust standard library pinned for $target" ;;
        esac
        _get_dist rust-std-$package_version-$target $hash
    done
}

install() {
    local dist target
    for dist in rustc-$package_version-$rust_host cargo-$package_version-$rust_host \
                $(for target in $rust_targets; do echo rust-std-$package_version-$target; done); do
        sh $source_dir/$dist/install.sh --destdir=$package_install_dir --prefix=$prefix \
            --disable-ldconfig
    done
    move_to_docs_component

    # The programs ask for the loader at /lib, where the build machine may have none: they run
    # through the loader of LFS_TOOL_DIR, with its libraries. rustc finds its own libraries from the
    # location of librustc_driver, in LFS_TOOL_DIR's lib.
    local rtld=$(find $LFS_TOOL_DIR$prefix/lib -maxdepth 1 -name 'ld-linux-*.so.*' | head -1)
    local bin=$package_install_dir$prefix/bin libexec=$package_install_dir$prefix/libexec
    mkdir -pv $libexec
    mv -v $bin/rustc $bin/cargo $libexec/
    cat > $bin/rustc <<EOF
#!/bin/sh
exec $rtld --library-path $LFS_TOOL_DIR$prefix/lib $LFS_TOOL_DIR$prefix/libexec/rustc "\$@"
EOF
    # Build scripts and procedural macros, which cargo builds for the build machine and runs, are
    # linked like the other programs of LFS_TOOL_DIR.
    cat > $bin/cargo <<EOF
#!/bin/sh
export CARGO_TARGET_$(echo $rust_host | tr a-z- A-Z_)_LINKER=$LFS_TOOL_DIR$prefix/libexec/cargo-linker
exec $rtld --library-path $LFS_TOOL_DIR$prefix/lib $LFS_TOOL_DIR$prefix/libexec/cargo "\$@"
EOF
    cat > $libexec/cargo-linker <<EOF
#!/bin/sh
exec $CC $LDFLAGS "\$@"
EOF
    chmod -v 755 $bin/rustc $bin/cargo $libexec/cargo-linker
}
