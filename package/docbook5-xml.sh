: ${package_version:=5.0}
# Debian's orig tarball: upstream releases the schemas as a zip archive.
: ${package_source:=https://deb.debian.org/debian/pool/main/d/docbook5-xml/docbook5-xml_$package_version.orig.tar.gz}
: ${package_source_hash:=sha256:65b59448bb319ad39535b82856bb08959ea5d52588ac21fd0f45b7d45c5491a6}
: ${package_description:=DocBook 5 schemas, which check the sources of manual pages that are written in it.}
: ${package_license:=DocBook-Schema}

package_source_dir=$source_dir/docbook5-xml-$package_version.orig

# The RELAX NG schemas, which xmllint checks DocBook 5 sources against. The program that makes the
# pages from them sets the catalog that maps the schema's web address to this copy.
install() {
    local dest=$package_install_dir$prefix/share/xml/docbook/docbook5
    mkdir -pv $dest
    cp -r $package_source_dir/docbook-$package_version/rng $dest/
}
