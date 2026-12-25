bail() {
    echo "$@" >&2
    exit 1
}

usage() {
    bail "Usage: $(basename "$0") $*"
}

stage() {
    if [ -t 1 ]; then
        echo
        echo "---[ $* ]"
    fi
}

# Downloads a URL into a directory, where it stays only if it has the digest given (verify_hash).
fetch_url() {
    local url=$1 dest=$2 hash=$3 tmp
    mkdir -p "$dest"
    # The download has a name of its own until it is complete: builds that run at once share
    # downloads, and one would take another's partial file for the whole.
    tmp=$(mktemp "$dest/${url##*/}.XXXXXX.tmp")
    wget -O "$tmp" "$url" && ( verify_hash "$tmp" "$hash" ) && chmod 644 "$tmp" \
        && mv "$tmp" "$dest/${url##*/}" || {
        rm -f "$tmp"
        bail "Failed to download $url"
    }
}

# Verifies a file against a digest given as algo:hexdigest (sha256:abc...), with the algorithm's
# checker (sha256sum).
verify_hash() {
    local file=$1 hash=$2
    local algo=${hash%%:*} digest=${hash#*:}
    printf '%s  %s\n' "$digest" "$file" | "${algo}sum" -c - \
        || bail "Integrity check failed for $file: expected $hash, found" \
            "$algo:$("${algo}sum" < "$file" | cut -d' ' -f1)"
}

# Unpacks an archive into a directory.
unpack() {
    tar xf "$1" -C "$2"
}

# Downloads an archive and unpacks it, in the package's category of source_dir.
get() {
    local url=$1
    # Expected source hash, "algo:hexdigest" (package_source_hash).
    local hash=$2
    local dir=$package_category
    local archive=${url##*/}
    mkdir -p $source_dir/$dir
    [ -f $LFS_DOWNLOAD_DIR/$dir/$archive ] || fetch_url "$url" "$LFS_DOWNLOAD_DIR/$dir" "$hash"
    verify_hash "$LFS_DOWNLOAD_DIR/$dir/$archive" "$hash"
    unpack $LFS_DOWNLOAD_DIR/$dir/$archive $source_dir/$dir
}
