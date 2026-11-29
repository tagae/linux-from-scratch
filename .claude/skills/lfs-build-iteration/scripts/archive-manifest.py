"""Prints a manifest of a package archive, to compare two builds of a package with diff.

Usage: python3 -I archive-manifest.py ARCHIVE.tar.xz > manifest

One line per entry, sorted by path: F path mode sha256-prefix, L path -> target (symlink),
H path -> target (hard link), D path mode. Modification times, owners and sizes are left out: they say
nothing about the contents. Two builds of a package that match line for line installed the same files.
"""
import hashlib
import sys
import tarfile

lines = []
# A stream, read in the archive's order: going back in a compressed archive decompresses it anew.
with tarfile.open(sys.argv[1], "r|*") as archive:
    for member in archive:
        mode = oct(member.mode & 0o7777)[2:]
        if member.issym():
            line = f"L {member.name} -> {member.linkname}"
        elif member.islnk():
            line = f"H {member.name} -> {member.linkname}"
        elif member.isdir():
            line = f"D {member.name} {mode}"
        elif member.isfile():
            digest = hashlib.sha256(archive.extractfile(member).read()).hexdigest()[:16]
            line = f"F {member.name} {mode} {digest}"
        else:
            line = f"? {member.name} {member.type!r}"
        lines.append((member.name, line))
for _, line in sorted(lines, key=lambda entry: entry[0]):
    print(line)
