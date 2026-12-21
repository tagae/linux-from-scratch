# Boots the image under QEMU exactly as `./lfs qemu` does, logs in, and leaves the shell ready for
# input. Source it at the top level of an expect script, run from the repo root. It reads the
# environment that qemu-check sets: LFS_PROFILE, IMAGE_COPY (the image to boot), LFS_QEMU_EXTRA (more
# QEMU arguments, read by `lfs qemu`) and TIMEOUT (seconds, default 400). It logs in as root, or as
# the regular account with LOGIN_AS=user, LFS_USER (the user running it by default), with the
# passwords that the image was built with (LFS_ROOT_PASSWORD, LFS_PASSWORD, none by default).
#
# The script has the procedures of check/testing.tcl and check/console.tcl: run_ok, wait_for,
# run_unlocking, blank_disk, plug_in and the rest. The images of disks go as it exits.

source [file join [file dirname [file normalize [info script]]] .. .. .. .. check testing.tcl]

set timeout [env_or TIMEOUT 400]
set env(LFS_USER) [env_or LFS_USER [exec id -un]]
make_work_directory
log_user 1
boot_image $env(IMAGE_COPY)
login [env_or LOGIN_AS root]
