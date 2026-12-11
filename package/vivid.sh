: ${package_version:=0.11.1}
: ${package_source:=https://github.com/sharkdp/vivid/archive/refs/tags/v$package_version/vivid-$package_version.tar.gz}
: ${package_source_hash:=sha256:a43ccfbc6554055181a08f2740664f9280fa2d0e57c4641850c60dd0e5323720}
: ${package_description:=Generator of LS_COLORS, the colors of ls, from themes.}
# The program's own licence, and that of the crates that it links, taken as MIT where they offer it
# (all but ansi_colours, which is the LGPL's, linked statically: the pinned sources, which build the
# program again, are the ones that the licence asks to give).
: ${package_license:=MIT AND LGPL-3.0-or-later}

# Rust names the platform with its own vendor, and the system has glibc.
rust_target=$target_arch-unknown-$target_kernel-gnu${target_eabi:-}

# The crates are downloaded by the tools' cargo before the build, each checked against its hash in
# Cargo.lock, which the source pins, and the build runs offline.
export CARGO_HOME=$LFS_DOWNLOAD_DIR/cargo

prepare() {
    cargo fetch --locked --manifest-path $package_source_dir/Cargo.toml
}

# The themes and the file types are embedded in the program, which installs nothing else.
build() {
    # The platform's code is compiled and linked by the cross toolchain. The paths of the crates'
    # sources, which panic messages quote, are not those of the build machine.
    export CC_$(echo $rust_target | tr - _)=$host-gcc AR_$(echo $rust_target | tr - _)=$host-ar
    export RUSTFLAGS=--remap-path-prefix=$CARGO_HOME=/cargo

    # The program is the only thing linked for the platform, so the cross linker goes to that one
    # compilation, instead of to cargo's setting for the platform's triple, which is also the one
    # for build scripts and procedural macros, run on the build machine, when the platform has the
    # build machine's own triple. The source's directory is the one cargo runs in, so that the
    # paths of the program's own sources are relative.
    local target_dir=$PWD/target
    ( cd $package_source_dir && cargo rustc --release --locked --offline --target $rust_target \
        --target-dir $target_dir --bin vivid -- -C linker=$host-gcc )
}

install() {
    mkdir -pv $package_install_dir$prefix/bin
    cp -v target/$rust_target/release/vivid $package_install_dir$prefix/bin/
    cargo_list_crates --target $rust_target --manifest-path $package_source_dir/Cargo.toml
}
