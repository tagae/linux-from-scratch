: ${package_version:=261.6}
: ${package_source:=https://github.com/systemd/systemd/archive/v$package_version/systemd-$package_version.tar.gz}
: ${package_source_hash:=sha256:b520125762e973a34ac91cb3ca1da1469d7d791927cf240b5eb4e900816472e2}
: ${package_description:=System and service manager.}
: ${package_license:=LGPL-2.1-or-later AND GPL-2.0-or-later AND MIT AND BSD-3-Clause}
: ${package_cpe:=a:systemd_project:systemd:$package_version}
readonly package_patches="reread-partition-table.patch run0-terminal-owner.patch"

prepare() {
    case $package_component in
        systemd)
            meson_prepare

            # timedated sets the clock and the time zone over D-Bus (timedatectl), for root and for
            # whoever polkit lets.
            # logind keeps the sessions of the logins that pam_systemd registers, each in a scope of
            # its own that stops before the file systems unmount, and powers the machine off and
            # restarts it for whoever polkit lets. It brings pam_systemd, which links PAM.
            : ${timedated:=no} ${logind:=no} ${man:=no} ${bash_completion:=no}
            # localed sets the keymap of vconsole.conf over D-Bus (localectl), for root and for
            # whoever polkit lets.
            : ${localed:=no}
            # The devices of crypttab(5) (libcryptsetup), and the unlocking of them with FIDO2
            # security keys (libfido2, which takes openssl too). The variant `libudev` builds
            # that library alone, for what is built against it before systemd. It does without
            # libkmod, libseccomp, libmount and libblkid, which libudev does not link, so that it
            # can be built before them.
            : ${libcryptsetup:=no} ${libfido2:=no} ${openssl:=no}
            # The hardware database: its sources, and systemd-hwdb. The variant `tools` runs on the
            # build machine, to compile the database as systemd installs (below): it builds
            # systemd-hwdb alone, linked statically with the code that it shares with the rest, and
            # without libkmod and libseccomp, which the tools lack.
            : ${hwdb:=no}
            # systemd-vconsole-setup, which udev's rule runs for every console driver that appears,
            # to load the font and the keymap of vconsole.conf with kbd's programs.
            : ${vconsole:=no}
            local runtime_libs=enabled storage_libs=enabled udev_shared=true
            case ${package_variant:-} in
                libudev)
                    runtime_libs=disabled storage_libs=disabled
                    ;;
                tools)
                    runtime_libs=disabled udev_shared=false
                    ;;
            esac

            # polkit's policies of the services that ask it who may change what.
            local polkit=disabled
            case $timedated$localed$logind in
                *yes*) polkit=enabled ;;
            esac

            # Pinned because meson would otherwise take them from the build machine: libdir (a
            # multiarch directory), split-bin (whether /usr/sbin is a symlink) and the system
            # UID/GID ranges (/etc/login.defs); the ranges match the login.defs that shadow
            # installs.
            # A feature is on only if named here (auto_features): what a build holds depends on the
            # options, not on the packages that the profile happens to install before systemd. A
            # feature that is on is required, so that a missing library fails the build.
            # The journal stays in memory, which spares SD cards; creating /var/log/journal makes
            # it persistent.
            # The build scripts run through their `#!/usr/bin/env python3` shebang and need jinja2,
            # which the Python of LFS_TOOL_DIR has, unlike whichever python3 the build machine has
            # first in PATH. Meson, ninja and what they run all see the former first.
            env PATH=$LFS_TOOL_DIR/usr/bin:$PATH meson setup $package_source_dir \
                ${host:+--cross-file cross.ini} \
                ${prefix:+--prefix=$prefix} \
                --libdir=lib \
                --buildtype=release \
                -Dmode=release \
                -Dauto_features=disabled \
                -Dsplit-bin=true \
                -Dsystem-alloc-uid-min=101 \
                -Dsystem-uid-max=999 \
                -Dsystem-alloc-gid-min=101 \
                -Dsystem-gid-max=999 \
                -Dnobody-group=nogroup \
                -Ddev-kvm-mode=0660 \
                -Dman=$([ $man = yes ] && echo enabled || echo disabled) \
                -Dhtml=disabled \
                -Dtranslations=false \
                -Dtests=false \
                -Dpam=$([ $logind = yes ] && echo enabled || echo disabled) \
                -Dpamconfdir=no \
                -Dfirstboot=false \
                -Dsysusers=false \
                -Dhomed=disabled \
                -Dlogind=$([ $logind = yes ] && echo true || echo false) \
                -Duserdb=false \
                -Dldconfig=false \
                -Drpmmacrosdir=no \
                -Dukify=disabled \
                -Dbootloader=disabled \
                -Dsysupdate=disabled \
                -Drepart=disabled \
                -Dopenssl=$([ $openssl = yes ] && echo enabled || echo disabled) \
                -Dtpm2=disabled \
                -Dima=false \
                -Dipe=false \
                -Dsmack=false \
                -Dp11kit=disabled \
                -Dlibcryptsetup=$([ $libcryptsetup = yes ] && echo enabled || echo disabled) \
                -Dlibfido2=$([ $libfido2 = yes ] && echo enabled || echo disabled) \
                -Dzlib=disabled \
                -Dfdisk=disabled \
                -Dnetworkd=false \
                -Dresolve=false \
                -Dtimesyncd=false \
                -Dhostnamed=false \
                -Dlocaled=$([ $localed = yes ] && echo true || echo false) \
                -Dxkbcommon=disabled \
                -Dtimedated=$([ $timedated = yes ] && echo true || echo false) \
                -Dmachined=false \
                -Dnspawn=disabled \
                -Dportabled=false \
                -Dimportd=disabled \
                -Dmountfsd=false \
                -Dnsresourced=false \
                -Dsysext=false \
                -Dstoragetm=false \
                -Dnss-myhostname=false \
                -Dnss-mymachines=disabled \
                -Dnss-resolve=disabled \
                -Dnss-systemd=false \
                -Dhwdb=$([ $hwdb = yes ] && echo true || echo false) \
                -Dcoredump=false \
                -Doomd=false \
                -Dpstore=false \
                -Dhibernate=false \
                -Dquotacheck=false \
                -Dbacklight=false \
                -Drfkill=false \
                -Dvconsole=$([ $vconsole = yes ] && echo true || echo false) \
                -Defi=false \
                -Dremote=disabled \
                -Dxdg-autostart=false \
                -Dkernel-install=false \
                -Dbinfmt=false \
                -Dsysinstall=false \
                -Dinitrd=false \
                -Denvironment-d=false \
                -Dbashcompletiondir=$([ $bash_completion = yes ] \
                    && echo $prefix/share/bash-completion/completions || echo no) \
                -Dzshcompletiondir=no \
                -Djournal-storage-default=auto \
                -Dcreate-log-dirs=false \
                -Dkmod=$runtime_libs \
                -Dseccomp=$runtime_libs \
                -Dlink-udev-shared=$udev_shared \
                -Dlibmount=$storage_libs \
                -Dblkid=$storage_libs \
                -Dlibcrypt=$runtime_libs \
                -Dpolkit=$polkit \
                -Dlibcryptsetup-plugins=$([ $libcryptsetup = yes ] && echo enabled || echo disabled)
            ;;
        *)
            default_prepare
            ;;
    esac
}

build() {
    case $package_component in
        systemd)
            case ${package_variant:-} in
                libudev)
                    env PATH=$LFS_TOOL_DIR/usr/bin:$PATH ninja libudev src/libudev/libudev.pc
                    ;;
                tools)
                    env PATH=$LFS_TOOL_DIR/usr/bin:$PATH ninja systemd-hwdb
                    ;;
                *)
                    env PATH=$LFS_TOOL_DIR/usr/bin:$PATH ninja
                    ;;
            esac
            ;;
        *)
            default_build
            ;;
    esac
}

install() {
    case $package_component in
        systemd)
            if [ "${package_variant:-}" = libudev ]; then
                local lib=$package_install_dir$prefix/lib
                mkdir -pv $lib/pkgconfig $package_install_dir$prefix/include
                # Beside the library and its links, meson keeps its objects in a directory.
                local file
                for file in libudev.so*; do
                    [ -d $file ] || cp -Pv $file $lib/
                done
                cp -v src/libudev/libudev.pc $lib/pkgconfig/
                cp -v $package_source_dir/src/libudev/libudev.h $package_install_dir$prefix/include/
                return
            fi
            if [ "${package_variant:-}" = tools ]; then
                mkdir -pv $package_install_dir$prefix/bin
                cp -v systemd-hwdb $package_install_dir$prefix/bin/
                return
            fi

            DESTDIR=$package_install_dir env PATH=$LFS_TOOL_DIR/usr/bin:$PATH ninja install

            # The static accounts (root, locked, and systemd's own users), the hardening of the BPF
            # compiler, which the kernel has for systemd, and the kernel settings, in place of
            # systemd's own.
            cp -rv $package_files_dir/etc $package_files_dir/usr $package_install_dir/
            chmod -v 0600 $package_install_dir/etc/shadow

            # Seats are for graphics and input devices, and so are the power buttons that logind
            # watches: a login on a serial console has neither, so the rules that tag devices for
            # them, and the database of seats, are left out, before the database is compiled.
            local udev=$package_install_dir$prefix/lib/udev
            rm -fv $udev/rules.d/70-power-switch.rules $udev/rules.d/71-seat.rules \
                $udev/rules.d/73-seat-late.rules $udev/hwdb.d/60-seat.hwdb

            # The root is read-only, so the database is compiled now rather than by
            # systemd-hwdb-update.service, which the compiled database keeps from running.
            # The program is the build machine's (`lfs_tools_install systemd`), and the file is
            # the same on the platform: its format has fixed sizes, little-endian.
            [ "${hwdb:-no}" != yes ] || systemd-hwdb --root=$package_install_dir --usr update
            # Nothing reads the sources of the database afterwards.
            rm -rf $udev/hwdb.d

            # X11's xinit script and socket directories are installed unconditionally; nothing here
            # uses X11.
            rm -rf $package_install_dir/etc/X11
            rm -v $package_install_dir$prefix/lib/tmpfiles.d/x11.conf

            # logind's example of a polkit rule is documentation: the rules are the system's own.
            rm -fv $package_install_dir$prefix/share/polkit-1/rules.d/*.rules.example

            # The factory copies of /etc/pam.d are for modules that the system lacks: the profile
            # has its own.
            rm -rv $package_install_dir$prefix/share/factory/etc/pam.d

            # pam_systemd_loadkey passes a key to the home directories of homed, which is off.
            rm -fv $package_install_dir$prefix/lib/security/pam_systemd_loadkey.so \
                $package_install_dir$prefix/share/man/man8/pam_systemd_loadkey.8

            # Nothing runs in the manager of an account's services (`systemd --user`): sessions are
            # of the class that starts none. No presets are applied either.
            local lib=$package_install_dir$prefix/lib
            rm -rf $lib/systemd/user $lib/systemd/user-preset $lib/systemd/system-preset \
                $lib/systemd/system/user@.service $lib/systemd/system/user@.service.d \
                $lib/systemd/system/user@0.service.d $package_install_dir$prefix/share/user-tmpfiles.d \
                $package_install_dir/etc/systemd/user.conf $package_install_dir/etc/xdg/systemd/user

            # Tools that cannot work here: bootctl (there is no boot loader), and systemd-sbsign and
            # systemd-keyutil (for Secure Boot).
            local share=$package_install_dir$prefix/share
            rm -fv $package_install_dir$prefix/bin/bootctl \
                $lib/systemd/systemd-sbsign $lib/systemd/systemd-keyutil \
                $share/bash-completion/completions/bootctl

            # run0 runs a command as another account in a session of its own, which takes PAM and
            # logind.
            [ "${logind:-no}" = yes ] || rm -fv $package_install_dir$prefix/bin/run0 \
                $share/bash-completion/completions/run0 $share/man/man1/run0.1

            # Images have an MBR partition table, which GPT auto-discovery does not apply to.
            local generators=$package_install_dir$prefix/lib/systemd/system-generators
            rm -v $generators/systemd-gpt-auto-generator

            # Upstream installs some manual pages whatever the options: that of the generator
            # above, those of systemd-inhibit (logind), the battery check, the generator of importd,
            # sysusers and the volatile root. And the pages of what is left out above.
            local pages=$share/man
            [ "${logind:-no}" = yes ] || rm -fv $pages/man1/systemd-inhibit.1
            rm -fv $pages/man1/bootctl.1 $pages/man1/systemd-sbsign.1 \
                $pages/man1/systemd-keyutil.1 $pages/man5/user@.service.5 \
                $pages/man5/systemd-user.conf.5 $pages/man5/user.conf.d.5
            rm -fv $pages/man8/systemd-battery-check.service.8 \
                $pages/man8/systemd-gpt-auto-generator.8 \
                $pages/man8/systemd-import-generator.8 \
                $pages/man8/systemd-sysusers.8 $pages/man8/systemd-sysusers.service.8 \
                $pages/man8/systemd-volatile-root.8 $pages/man8/systemd-volatile-root.service.8

            # What no system here uses, and upstream builds whatever the options, with its units,
            # sockets, generator, completion, policy and pages. First the services that a socket
            # starts as root for any account that connects: the storage providers, the credentials
            # (no TPM here, and no key outlasts a boot), the factory reset and the reports.
            local bin=$package_install_dir$prefix/bin sbin=$package_install_dir$prefix/sbin
            local system=$lib/systemd/system completions=$share/bash-completion/completions
            local actions=$share/polkit-1/actions
            rm -rfv $bin/storagectl $sbin/mount.storage $lib/systemd/systemd-storage-* \
                $system/systemd-storage-* $system/*.wants/systemd-storage-* \
                $completions/storagectl $actions/io.systemd.storage.policy \
                $pages/man1/storagectl.1 $pages/man1/mount.storage.1 $pages/man8/systemd-storage-*
            rm -rfv $bin/systemd-creds $system/systemd-creds* $system/*.wants/systemd-creds* \
                $completions/systemd-creds $actions/io.systemd.credentials.policy \
                $pages/man1/systemd-creds.1
            rm -rfv $lib/systemd/systemd-factory-reset $generators/systemd-factory-reset-generator \
                $system/*factory-reset* $system/*.wants/*factory-reset* \
                $pages/man8/systemd-factory-reset*
            rm -rfv $lib/systemd/systemd-report* $system/systemd-report-* \
                $pages/man1/systemd-report.1
            # Devices of dm-verity and dm-integrity, which no image here has: the profiles that
            # install libcryptsetup open LUKS devices alone.
            rm -rfv $lib/systemd/systemd-veritysetup $lib/systemd/systemd-integritysetup \
                $generators/systemd-veritysetup-generator \
                $generators/systemd-integritysetup-generator \
                $system/*veritysetup* $system/*integritysetup* \
                $system/*.wants/*veritysetup* $system/*.wants/*integritysetup* \
                $pages/man5/veritytab.5 $pages/man5/integritytab.5 \
                $pages/man8/systemd-veritysetup* $pages/man8/systemd-integritysetup*
            # SSH: no sshd or ssh runs here for the generator and the proxy to reach.
            rm -rfv $lib/systemd/systemd-ssh-issue $lib/systemd/systemd-ssh-proxy \
                $generators/systemd-ssh-generator $system/ssh-access.target \
                $lib/systemd/ssh_config.d $lib/tmpfiles.d/20-systemd-ssh-generator.conf \
                $package_install_dir/etc/ssh \
                $pages/man1/systemd-ssh-issue.1 $pages/man1/systemd-ssh-proxy.1 \
                $pages/man8/systemd-ssh-generator.8
            # Disk images (DDI) and the options of fstab that grow and make file systems: the
            # systems have no fstab, and no image to inspect.
            rm -rfv $bin/systemd-dissect $bin/systemd-mstack $bin/systemd-vpick \
                $sbin/mount.ddi $sbin/mount.mstack $lib/systemd/systemd-validatefs \
                $lib/systemd/systemd-sysroot-fstab-check $lib/systemd/systemd-growfs \
                $lib/systemd/systemd-makefs $system/systemd-loop@.service \
                $system/systemd-validatefs@.service $system/systemd-growfs* \
                $completions/systemd-dissect $completions/systemd-vpick \
                $pages/man1/mount.ddi.1 $pages/man1/mount.mstack.1 $pages/man1/systemd-dissect.1 \
                $pages/man1/systemd-mstack.1 $pages/man1/systemd-vpick.1 \
                $pages/man7/systemd.mstack.7 $pages/man8/systemd-loop@.service.8 \
                $pages/man8/systemd-validatefs@.service.8 \
                $pages/man8/systemd-growfs* $pages/man8/systemd-makefs*
            # Suspending, which the Pi cannot do; the network generator, as there is no networkd;
            # and the boot and battery checks, for boot loaders and portable computers.
            rm -rfv $lib/systemd/systemd-sleep $system/sleep.target $system/suspend.target \
                $system/systemd-suspend.service $package_install_dir/etc/systemd/sleep.conf \
                $pages/man5/sleep.conf.d.5 $pages/man5/systemd-sleep.conf.5 \
                $pages/man8/systemd-sleep.8 $pages/man8/systemd-suspend.service.8 \
                $pages/man8/systemd-hibernate.service.8 $pages/man8/systemd-hybrid-sleep.service.8 \
                $pages/man8/systemd-suspend-then-hibernate.service.8
            rm -rfv $lib/systemd/systemd-network-generator \
                $system/systemd-network-generator.service $pages/man8/systemd-network-generator*
            rm -rfv $lib/systemd/systemd-battery-check $lib/systemd/systemd-boot-check-no-failures \
                $system/systemd-boot-check-no-failures.service $pages/man8/systemd-battery-check.8 \
                $pages/man8/systemd-boot-check-no-failures*

            # The catalogs, which `journalctl -x` adds explanations from, and the service that indexes
            # them, and the presets of an initramfs, which there is none of.
            rm -rfv $lib/systemd/catalog $lib/systemd/initrd-preset \
                $system/systemd-journal-catalog-update.service \
                $system/*.wants/systemd-journal-catalog-update.service

            # Empty directories for configuration and drop-ins (sysctl.d, system-shutdown...),
            # which systemd reads only when they exist: whoever adds a file creates its directory.
            find $package_install_dir -type d -empty -delete

            move_to_dev_component
            move_to_docs_component
            ;;
        dev)
            install_component
            ;;
        *)
            default_install
            ;;
    esac
}
