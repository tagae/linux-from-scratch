: ${package_version:=1.79.2}
: ${package_source:=https://github.com/docbook/xslt10-stylesheets/releases/download/release/$package_version/docbook-xsl-$package_version.tar.bz2}
: ${package_source_hash:=sha256:316524ea444e53208a2fb90eeb676af755da96e1417835ba5f5eb719c81fa371}
: ${package_description:=DocBook XSL stylesheets for sources in the namespace of DocBook 5, which make manual pages from them.}
: ${package_license:=DocBook-XML AND Zlib}

package_source_dir=$source_dir/docbook-xsl-$package_version

# The stylesheets of manual pages and of HTML, with what they import. Those of docbook-xsl are for
# DocBook 4, whose elements have no namespace: these are for DocBook 5's.
install() {
    local dest=$package_install_dir$prefix/share/xml/docbook/xsl-ns
    mkdir -pv $dest
    cd $package_source_dir
    cp -r VERSION.xsl common highlighting html lib manpages profiling $dest/
}
