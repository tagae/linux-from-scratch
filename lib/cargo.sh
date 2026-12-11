# Cargo Packages
# --------------
#
# Helpers for the recipes of packages that are built with cargo.

# Lists, for the SBOM (lib/sbom.sh), the crates that cargo links into what it builds from the
# source: not those of build scripts, procedural macros and tests, none of whose code is in what is
# installed. The arguments are those of `cargo tree` that select what is built (--manifest-path,
# --target). A line of the list holds, separated by tabs, a crate's name, version, SHA-256, which
# the source's Cargo.lock pins, and licence. The list is part of the package, under usr/share/lfs,
# which no image holds.
cargo_list_crates() {
    local list=$package_install_dir/usr/share/lfs/crates/$package_name tree
    tree=$(cargo tree --locked --offline "$@" --edges normal,no-proc-macro --prefix none \
        --format '{p};{l}')
    mkdir -pv ${list%/*}
    # A line of the tree is `<name> v<version>;<licence>`, with ` (*)` after it where the crate was
    # listed before. The crates that are part of the source have a path after their version, and no
    # digest in Cargo.lock. A `/` in a licence is cargo's old spelling of OR.
    printf '%s\n' "$tree" | awk '
        FNR == NR {
            split($0, quoted, "\"")
            if ($1 == "name") name = quoted[2]
            else if ($1 == "version") version = quoted[2]
            else if ($1 == "checksum") digest[name " v" version] = quoted[2]
            next
        }
        {
            sub(/ \(\*\)$/, "")
            split($0, field, ";")
            if (!(field[1] in digest)) next
            split(field[1], crate, " v")
            gsub(/ *\/ */, " OR ", field[2])
            printf "%s\t%s\t%s\t%s\n", crate[1], crate[2], digest[field[1]],
                field[2] == "" ? "NOASSERTION" : field[2]
        }' $package_source_dir/Cargo.lock - | sort -u > $list
    [ -s $list ] || bail "$package_name: cargo lists no crate"
}
