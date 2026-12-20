: ${package_version:=0.1.0}
: ${package_description:=Raspberry Pi firmware configuration and kernel command line.}
: ${package_license:=MIT}

install() {
    mkdir -pv $package_install_dir/boot
    cd $package_install_dir/boot

    # The platform's device tree, which the firmware would otherwise pick by board revision, under
    # its downstream name, and the serial port for the console, on which the firmware logs what it
    # does before it starts the kernel (uart_2ndstage).
    cat > config.txt <<EOF
device_tree=${dev_tree_blob##*/}
enable_uart=1
uart_2ndstage=1
EOF

    # Where the caller asks for it, the console is on a display too.
    : ${display_console:=no}

    # The root file system is the subvolume that images boot (see lib/image.sh), which the kernel
    # mounts read-only when the caller asks for it: the systems have no fstab, so the root stays as
    # the kernel mounts it.
    : ${read_only_root:=no}
    local root_mode
    case $read_only_root in
        yes) root_mode=ro ;;
        no) root_mode=rw ;;
    esac

    # The kernel's messages reach the display (tty0) as well as the serial line, which stays
    # /dev/console, as the last console= of the command line. The firmware sets up the framebuffer as
    # though a display were connected at power-on, so that one can be plugged in later, and leaves no
    # black border around it.
    local display_args
    case $display_console in
        yes)
            display_args='console=tty0 '
            printf '%s\n' hdmi_force_hotplug=1 disable_overscan=1 >> config.txt
            ;;
        no) display_args= ;;
    esac

    # More parameters of the caller's for the kernel come last, where a line that is too long for the
    # kernel loses them first.
    : ${kernel_args:=}
    echo "$display_args$(root_cmdline $root_mode)${kernel_args:+ $kernel_args}" > cmdline.txt
}
