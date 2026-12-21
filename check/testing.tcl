# Procedures for the scripts that try a system out in QEMU, on top of those of check/console.tcl: the
# tests of the profiles, which check/test runs, and the QEMU scripts of the skills. They check what a
# command printed, make USB sticks and plug them in, and answer prompts for a passphrase.

source [file join [file dirname [file normalize [info script]]] console.tcl]

# Makes the directory of the run, `work`, for the images of disks. It goes as the script exits.
proc make_work_directory {} {
    global work
    set work [exec mktemp -d [env_or TMPDIR /tmp]/lfs-test.XXXXXX]
    exit -onexit {file delete -force $work}
}

# Fails unless the two are equal.
proc expect_equal {actual expected what} {
    if {$actual ne $expected} {
        fail "$what: expected '$expected', got '$actual'"
    }
}

# Fails unless the text matches the regular expression.
proc expect_match {text pattern what} {
    if {![regexp -- $pattern $text]} {
        fail "$what: '$text' does not match '$pattern'"
    }
}

# Fails unless every line of the file of the profile is in the text, as the console showed it. The
# file is what the build copies into the system, so $LFS_USER in it is the account's name, and a line
# with a backslash is left out, as agetty expands the escapes of the issue.
proc expect_lines_of {text file what} {
    global env
    set in [open $file]
    set lines [split [string map [list {$LFS_USER} $env(LFS_USER)] [read $in]] "\n"]
    close $in
    foreach line $lines {
        if {[string trim $line] eq "" || [string first "\\" $line] >= 0} continue
        if {[string first $line $text] < 0} { fail "$what: the line '$line' is missing" }
    }
}

# Makes the image of a disk with nothing on it, of the size in MiB, in the directory of the run, and
# returns its path.
proc blank_disk {name mib} {
    global work
    set image $work/$name.img
    set out [open $image w]
    fconfigure $out -translation binary
    seek $out [expr {$mib * 1024 * 1024 - 1}]
    puts -nonewline $out "\0"
    close $out
    return $image
}

# QEMU arguments that attach a USB stick, for `boot`: a disk of 128 MiB, made blank once, which then
# keeps what is written to it. `unplug stick` pulls it out.
proc stick {} {
    global work
    set image $work/stick.img
    if {![file exists $image]} { blank_disk stick 128 }
    return "-drive if=none,id=stick,file=$image,format=raw -device usb-storage,id=stick,drive=stick"
}

# Fails if the console prints anything within the seconds. The system is idle at the login prompt, and
# a message there would land in the middle of what a person types.
proc expect_silence {seconds what} {
    # The proc's own timeout, as expect takes a braced list after -timeout for a single pattern.
    set timeout $seconds
    expect {
        -re {.+}  { fail "the console printed $what: [string trim [clean $expect_out(buffer)]]" }
        timeout   { }
        eof       { fail "QEMU exited while the console was idle $what" }
    }
}

# Fails if the console text, of a shutdown or a boot, shows a step that failed: systemd prints
# [FAILED] and what it was doing.
proc expect_no_failed_steps {text what} {
    set failed [regexp -all -inline {[^\n]*\[FAILED\][^\n]*} $text]
    if {$failed ne ""} { fail "$what: [join $failed {; }]" }
}

# Gives QEMU's monitor a command, which Ctrl-A c switches the console to and back, and returns what
# the monitor printed.
proc monitor {command} {
    send -- "\001c"
    expect {
        "(qemu) " { }
        timeout { fail "QEMU's monitor did not come up" }
        eof     { fail "QEMU exited when its monitor was asked for" }
    }
    send -- "$command\r"
    expect {
        "(qemu) " { set output [clean $expect_out(buffer)] }
        timeout { fail "QEMU's monitor did not answer: $command" }
        eof     { fail "QEMU exited on the monitor's command: $command" }
    }
    send -- "\001c"
    # The newline with which the monitor leaves the console.
    expect {
        "\n" { }
        timeout { fail "the console did not come back from QEMU's monitor" }
        eof     { fail "QEMU exited as the console came back from its monitor" }
    }
    return $output
}

# Plugs a USB stick, a disk image, into the running machine. Its id names it to `unplug`, and in the
# guest, where it is /dev/disk/by-id/usb-QEMU_QEMU_HARDDISK_<id>-0:0. The kernel finds the stick a
# while later, and then udev gives it to the group of the regular account.
proc plug_in {id image} {
    expect_match [monitor "drive_add 0 if=none,id=$id,file=$image,format=raw"] {OK} "the drive of the stick $id"
    expect_equal [regexp {Error} [monitor "device_add usb-storage,id=$id,drive=$id,serial=$id"]] 0 "plugging the stick $id in"
}

# Pulls a USB stick out. QEMU drops its drive with it, and the image keeps what was written.
proc unplug {id} {
    expect_equal [regexp {Error} [monitor "device_del $id"]] 0 "unplugging the stick $id"
}

# Fails unless the line fails, saying what matches the regular expression.
proc expect_refused {line pattern what} {
    lassign [run $line] output status
    expect_match $output $pattern $what
    if {$status == 0} { fail "$what succeeded" }
}

# Waits in the shell until the condition, a command, succeeds, trying it every second, and fails if it
# has not after the seconds.
proc wait_for {condition {seconds 30}} {
    run_ok "n=0; until $condition || \[ \$n -ge $seconds \]; do sleep 1; n=\$((n + 1)); done; $condition"
}

# Runs a line as run_ok does, typing the passphrase in the variable of that name at each prompt for
# one, and YES at each confirmation that asks for it in capital letters. cryptsetup, systemd's
# ask-password agent and systemd-cryptenroll ask like that.
proc run_unlocking {line} {
    global commands passphrase
    incr commands
    set id L$commands
    set output ""
    send -- "echo BEGIN''_$id; $line; echo END''_$id=\$?\r"
    expect {
        -re {Type 'yes' in capital letters\): ?} {
            append output $expect_out(buffer)
            send -- "YES\r"
            exp_continue
        }
        -re {(?:nter|erify)[^\r\n]*pass(?:phrase|word)[^\r\n]*?: ?} {
            append output $expect_out(buffer)
            # cryptsetup writes its prompt, and only then turns the echo off, which discards what
            # has arrived by then: the answer follows the prompt by a moment.
            after 1000
            send -- "$passphrase\r"
            exp_continue
        }
        -re "END_$id=(\[0-9\]+)" {
            append output $expect_out(buffer)
            set status $expect_out(1,string)
        }
        timeout { fail "the command did not finish: $line" }
        eof     { fail "QEMU exited during the command: $line" }
    }
    if {$status != 0} { fail "'$line' exited with $status, saying: [clean $output]" }
    return [clean $output]
}

# Adds the randomness of a YubiKey to the kernel's, as pi0-trust(7) tells. QEMU has no YubiKey, so
# the answer is ERR, and there is nothing to wait for.
proc add_yubikey_randomness {} {
    run_ok {gpg --list-keys}
    expect_match [run_ok {gpg-connect-agent 'SCD RANDOM 64' /bye | tee /dev/random | tail -n 1}] {ERR [0-9]+} "the answer with no YubiKey"
    run_ok {gpgconf --kill gpg-agent}
}
