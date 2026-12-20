# Boots the image under QEMU exactly as `./lfs qemu` does, logs in, and leaves the shell ready for
# input. Source it at the top level of an expect script, run from the repo root. It reads the
# environment that qemu-check sets: LFS_PROFILE, IMAGE_COPY (the image to boot), LFS_QEMU_EXTRA (more
# QEMU arguments, read by `lfs qemu`) and TIMEOUT (seconds, default 400). It logs in as root, or as
# the regular account with LOGIN_AS=user, LFS_USER (the user running it by default), with the
# passwords that the image was built with (LFS_ROOT_PASSWORD, LFS_PASSWORD, none by default).

source [file join [file dirname [file normalize [info script]]] .. .. .. .. check console.tcl]

set timeout [env_or TIMEOUT 400]
set env(LFS_USER) [env_or LFS_USER [exec id -un]]
log_user 1
boot_image $env(IMAGE_COPY)
login [env_or LOGIN_AS root]
# A console that shows every message of the kernel (pi0) would have them land in the middle of what a
# command prints. Only root may change its level.
if {[env_or LOGIN_AS root] eq "root"} { run {dmesg -n 4} }
