: ${package_version:=0.1.0}
: ${package_description:=Raspberry Pi firmware configuration and kernel command line.}
: ${package_license:=MIT}

install() {
    mkdir -pv $package_install_dir/boot
    cd $package_install_dir/boot

    # The platform's device tree, which the firmware would otherwise pick by board revision, under
    # its downstream name, and the serial port for the console.
    cat > config.txt <<EOF
device_tree=${dev_tree_blob##*/}
enable_uart=1
EOF

    # The root file system is the subvolume that images boot (see lib/image.sh), which the kernel
    # mounts read-only when the caller asks for it: the systems have no fstab, so the root stays as
    # the kernel mounts it.
    : ${read_only_root:=no}
    local root_mode
    case $read_only_root in
        yes) root_mode=ro ;;
        no) root_mode=rw ;;
    esac

    # Where the caller asks for it, the kernel's messages reach the display (tty0) as well as the
    # serial line, which stays /dev/console, as the last console= of the command line.
    : ${display_console:=no}
    local display_args
    case $display_console in
        yes) display_args='console=tty0 ' ;;
        no) display_args= ;;
    esac
    echo "$display_args$(root_cmdline $root_mode)" > cmdline.txt
}
