# Archives a package, unless it has an archive, and unpacks it into `package_install_dir`, which the
# caller sets: the `lfs_<destination>_install` functions and the phases of lib/tools.sh do. A
# profile calls those, never this.
lfs_install_package() {
    lfs_archive_package "$1"
    lfs_unarchive_package "$1"
}

lfs_archive_package() (
    archive=$(lfs_package_archive "$1")
    if [ -s $archive ] && [ -s $archive.sha256 ]; then
        exit 0
    fi

    lfs_fetch_dependencies "$1"
    lfs_source_package "$1"

    lfs_discard_outdated_source
    fetch
    lfs_apply_patches

    mkdir -pv $package_build_dir
    cd $package_build_dir
    prepare
    build

    package_install_dir=$package_stage_dir
    # Starts empty, so that the archive holds what `install` puts there and nothing left by an
    # earlier build.
    rm -rf "${package_install_dir:?}"
    mkdir -pv $package_install_dir
    install

    archive

    echo ${archive#"$LFS_ARCHIVE_DIR"/}
)

lfs_unarchive_package() (
    lfs_source_package "$1"
    unarchive
)

lfs_package_version() (
    lfs_source_package $1
    echo $package_version
)

# Prints the location of a package's archive.
lfs_package_archive() (
    lfs_source_package "$1"
    archive_filename
)

# Fetches a package's source and prints its location.
lfs_fetch_package() (
    lfs_source_package "$1"
    fetch >&2
    echo $package_source_dir
)

# Downloads the source of every package, without unpacking any.
# The recipes work in a source directory that is removed afterwards.
lfs_fetch_all() {
    local recipe
    unpack() { :; }
    for recipe in $(cd $package_dir && find . -name '*.sh' | sed 's|^\./||; s|\.sh$||' | sort); do
        lfs_fetch_package $recipe > /dev/null
    done
    rm -rf "${source_dir:?}"
}

# Fetches the sources from a package's `package_fetch_dependencies`,
# exposing each one's location as `<dependency>_source_dir`, with a `_` for every character of its
# name that is no letter or digit (`libgpg_error_source_dir`).
lfs_fetch_dependencies() {
    local dependency dependency_source_dir
    for dependency in $(lfs_source_package "$1"; echo ${package_fetch_dependencies:-}); do
        dependency_source_dir=$(lfs_fetch_package $dependency)
        eval "$(printf %s "$dependency" | tr -c '[:alnum:]' _)_source_dir=\$dependency_source_dir"
    done
}

# Discards the source of the package, for `fetch` to unpack it afresh, and its build directories with
# it: make would take what they hold for current, as the pristine files are older.
lfs_discard_source() {
    rm -rf "${package_source_dir:?}" "${package_work_dir:?}/build"
}

# Discards the source of the package if a patch applied to it is no longer one that the recipe
# lists, or its file differs from what was applied, or is missing: patch(1) applies a patch to the
# pristine source.
lfs_discard_outdated_source() {
    local stamp
    for stamp in $package_source_dir/.patched-*; do
        # A pattern that matches nothing stays as it is.
        [ -f $stamp ] || continue
        case " ${package_patches:-} " in
            *" ${stamp##*/.patched-} "*)
                ! sha256sum --check --status $stamp 2> /dev/null || continue
                ;;
        esac
        echo "$package_product: discarding $package_source_dir, whose patches are outdated"
        lfs_discard_source
        return 0
    done
}

# Applies to the source of the package the patches that its recipe lists in `package_patches`, files
# of the package's files directory, in that order. A recipe changes a source file with a patch,
# never by editing the file, and the framework alone applies it, so that the SBOM, which reads the
# same list, names every patch. The source's stamp of a patch holds the digest and the path of its
# file, and tells that it is applied.
lfs_apply_patches() {
    local file stamp
    for file in ${package_patches:-}; do
        stamp=$package_source_dir/.patched-$file
        ! [ -f $stamp ] || continue
        ( cd $package_source_dir && patch -N -p 1 -i $package_files_dir/$file ) || {
            # Discard half-patched source so that the next run re-extracts the pristine source.
            lfs_discard_source
            bail "Failed to apply $file; discarded $package_source_dir"
        }
        sha256sum $package_files_dir/$file > $stamp
    done
}

# Sources a package's recipe into the subshell of the caller. Functions with a leading underscore
# are private: recipes never call them.
lfs_source_package() {
    : ${package_name:=${1%#*}}
    : ${package_component=${1#*#}}
    # The category of a package is the directory of its name. What the package downloads, unpacks,
    # builds and archives goes in that directory of each state directory, so that packages of
    # different categories never share a path.
    : ${package_category:=$(dirname $package_name)}

    [ -f $package_dir/$package_name.sh ] || bail "Unknown package '$package_name'"

    fetch() {
        default_fetch
    }

    prepare() {
        default_prepare
    }

    build() {
        default_build
    }

    install() {
        default_install
    }

    archive() {
        default_archive
    }

    unarchive() {
        default_unarchive
    }

    default_fetch() {
        case ${package_source:-none} in
            https://*.tar.*|https://*.tgz)
                get $package_source "${package_source_hash:-}" $package_source_dir
                ;;
            none)
                echo "$package_product: nothing to fetch"
                ;;
            *)
                bail "Unsupported package source: $package_source"
                ;;
        esac
    }

    default_prepare() {
        echo "$package_product: nothing to prepare"
    }

    default_build() {
        echo "$package_product: nothing to build"
    }

    default_install() {
        # If a package exists, it is because there is something to install.
        bail "Unknown package product '$package_product'"
    }

    archive_filename() {
        echo $LFS_ARCHIVE_DIR/$package_key/$package_archive
    }

    default_archive() {
        local archive=$(archive_filename)
        mkdir -pv $(dirname $archive)
        # Moved into place only once complete, so an interrupted run never leaves an archive behind
        # that looks finished. Its digest is recorded first, so every archive has one.
        tar --owner=0 --group=0 --numeric-owner -cJf $archive.tmp -C $package_install_dir .
        echo "$(sha256sum < $archive.tmp | cut -d' ' -f1)  ${archive##*/}" > $archive.sha256
        mv $archive.tmp $archive
    }

    default_unarchive() {
        local archive=$(archive_filename)
        # Only an archive as it was built is installed.
        ( cd ${archive%/*} && sha256sum --check --quiet ${archive##*/}.sha256 ) \
            || bail "$archive does not match its recorded digest"
        # The builds that run at once share LFS_TOOL_DIR, and extracting a tool again rewrites the
        # files that another build is running. So LFS_TOOL_DIR records the digest of the archive
        # that it holds under the archive's name, and an archive is extracted only when it is not
        # the one there: the name is shared by the archives of the systems that build the same tool
        # apart, and the last to be extracted is the one installed.
        local installed=
        if [ "$package_install_dir" = "$LFS_TOOL_DIR" ]; then
            installed=$LFS_TOOL_DIR/.installed/${archive##*/}
            ! cmp -s $archive.sha256 $installed || return 0
        fi
        mkdir -pv $package_install_dir
        tar xf $archive -C $package_install_dir
        if [ -n "$installed" ]; then
            mkdir -p ${installed%/*}
            cp $archive.sha256 $installed
        fi
    }

    # The helpers of the package's category, lib/<category>.sh, if it has any, are for its recipes
    # alone. A category is named unlike the framework's files, which its recipes would load again.
    [ ! -f $lib_dir/$package_category.sh ] || . $lib_dir/$package_category.sh

    . $package_dir/$package_name.sh

    : ${package_release:=$package_name${package_variant:+-$package_variant}-$package_version}
    : ${package_files_dir:=$package_dir/$package_name}
    : ${package_source_dir:=$source_dir/$package_name-$package_version}
    # Sources are unpacked in the package's category, whatever the recipe sets: elsewhere, a package
    # of another category could unpack into the same directory.
    [ "$(dirname $package_source_dir)" = "$(dirname $source_dir/$package_name)" ] \
        || bail "$package_name: $package_source_dir is not in the directory of the package's category"
    : ${package_work_dir:=$LFS_WORK_DIR/$package_key/$package_release}
    : ${package_build_dir:=$package_work_dir/build/$package_component}
    : ${package_stage_dir:=$package_work_dir/stage/$package_component}
    : ${package_install_dir:=$package_stage_dir}
    if [ "$package_name" = "$package_component" ]; then
        : ${package_product:=$package_name}
        : ${package_deliverable:=$package_release}
    else
        : ${package_product:=$package_name#$package_component}
        : ${package_deliverable=$package_release-$package_component}
    fi
    # An archive holds code for the machine that runs what it installs, the platform that `host`
    # names, or else the build machine. Its name ends with that machine's architecture, so that no
    # build takes an archive of another architecture for its own.
    local machine=${host:-$build_arch}
    : ${package_archive=$package_deliverable.${machine%%-*}.tar.xz}

    # `package_install_dir` is the only writable var from the package API.
    readonly package_name package_component package_category \
             package_version package_release \
             package_source package_source_hash package_fetch_dependencies \
             package_files_dir package_source_dir \
             package_work_dir package_build_dir \
             package_archive \
             package_product package_deliverable
}
