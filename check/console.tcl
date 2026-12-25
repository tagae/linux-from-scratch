# Procedures that drive a system on the console of QEMU, for the scripts that boot one: check/test
# and the tests of the profiles, and the QEMU scripts of the skills. A script sources this file,
# sets `timeout`, the seconds that a phase (the boot, a command) may take, and boots an image with
# boot_image.
#
# The console is the one of `./lfs qemu`, run from the repository root.

# The console of a boot is longer than the 2000 bytes that expect keeps by default.
match_max -d 16384

# Commands run, to tell their markers apart.
set commands 0

# Whether the machine runs.
set running 0

# The value of an environment variable, or the default.
proc env_or {name default} {
    global env
    expr {[info exists env($name)] ? $env($name) : $default}
}

# Without the carriage returns and the escape sequences of the terminal (colours and character sets,
# bracketed paste, keypad mode).
proc clean {text} {
    regsub -all {\x1b(\[[0-9;:?]*[a-zA-Z]|\([A-Z0-9]|[=>])} [string map {"\r" ""} $text] "" text
    return $text
}

# Ends the script as failed: ends the line being written, such as the name of a test, with why, and
# shows what the console showed last, if the script logs it to the file `console`, which it keeps whole
# in work/check/.
proc fail {message} {
    global console
    puts "FAIL: $message"
    if {[info exists console]} {
        log_file
        set in [open $console]
        set lines [split [clean [read $in]] "\n"]
        close $in
        puts "    The console, last:"
        foreach line [lrange $lines end-20 end] {
            puts "        $line"
        }
        set kept work/check/[env_or LFS_PROFILE lfs]-[pid].console
        if {![catch {file mkdir work/check; file copy -force $console $kept}]} {
            puts "    The whole console: $kept"
        }
    }
    exit 1
}

# Waits for the login prompt, and returns the console up to there (the issue is the end of it). The
# match takes the whole prompt, its space too, which leaves nothing unread.
proc wait_for_login_prompt {what} {
    expect {
        "login: " { return [clean $expect_out(buffer)] }
        timeout  { fail "timed out waiting for the login prompt $what" }
        eof      { fail "QEMU exited before the login prompt $what" }
    }
}

# Boots the image up to the login prompt, with the QEMU arguments of LFS_QEMU_EXTRA besides those of
# the platform (LFS_PROFILE).
proc boot_image {image} {
    # spawn sets spawn_id where it is called, which every other procedure reads as the global.
    global spawn_id running
    spawn -noecho ./lfs qemu $image
    set running 1
    wait_for_login_prompt "after the boot"
}

# Logs in on the console, as root or as the regular account (user), LFS_USER, with the password that
# the image was built with (LFS_ROOT_PASSWORD, LFS_PASSWORD), and waits for the shell's prompt.
# Returns what the console printed meanwhile (the message of the day).
proc login {who} {
    global env
    if {$who eq "root"} {
        set name root
        set password [env_or LFS_ROOT_PASSWORD ""]
    } elseif {$who eq "user"} {
        set name $env(LFS_USER)
        set password [env_or LFS_PASSWORD ""]
    } else {
        error "login: who is root or user, not $who"
    }
    send -- "$name\r"
    expect {
        "Password:" {
            if {$password eq ""} { fail "$name asked for a password, which none was given for" }
            send -- "$password\r"
            expect {
                -re {[#$] $} { return [clean $expect_out(buffer)] }
                "Login incorrect" { fail "$name's password was refused" }
                timeout { fail "timed out after $name's password" }
                eof     { fail "QEMU exited after $name's password" }
            }
        }
        -re {[#$] $} { return [clean $expect_out(buffer)] }
        timeout { fail "timed out after the user name $name" }
        eof     { fail "QEMU exited after the user name $name" }
    }
}

# Runs a line in the shell, and returns its output (without the terminal's carriage returns) and its
# exit status, as a list. The markers are written from split strings, so that the shell's echo of the
# typed line does not match them: only what the shell prints does. The console, a serial line behind
# a pty, can end a line with two carriage returns.
proc run {line} {
    global commands
    incr commands
    set id C$commands
    send -- "echo BEGIN''_$id; $line; echo END''_$id=\$?\r"
    expect {
        -re "BEGIN_$id\[\r\n\]+(.*)END_$id=(\[0-9\]+)" {
            return [list [string trim [clean $expect_out(1,string)]] $expect_out(2,string)]
        }
        timeout { fail "the command did not finish: $line" }
        eof     { fail "QEMU exited during the command: $line" }
    }
}

# Fails unless the line exits with the status (0 by default); returns its output.
proc run_ok {line {expected 0}} {
    lassign [run $line] output status
    if {$status != $expected} {
        fail "'$line' exited with $status, not $expected, saying: $output"
    }
    return $output
}

# Logs out, back to the login prompt, and returns the console up to there (the issue).
proc logout {} {
    send -- "exit\r"
    return [wait_for_login_prompt "after logging out"]
}

# Restarts the machine from the shell of whoever is logged in, up to the login prompt of the new boot.
proc restart {} {
    send -- "reboot\r"
    wait_for_login_prompt "after the restart"
}

# Powers the machine off from the shell of whoever is logged in, which is up to the system to allow,
# waits for QEMU to exit, and returns the console up to there (the shutdown).
proc power_off {} {
    global running
    send -- "poweroff\r"
    expect {
        eof     { set shutdown [clean $expect_out(buffer)] }
        timeout { fail "timed out waiting for QEMU to exit after poweroff" }
    }
    lassign [wait] pid session os_error status
    if {$os_error != 0 || $status != 0} {
        fail "QEMU exited with status $status after poweroff"
    }
    set running 0
    return $shutdown
}
