# CMake Packages
# --------------
#
# Helpers for the recipes of packages that are built with CMake.

# Writes the toolchain file that tells CMake how to cross-compile for the platform, toolchain.cmake,
# into the build directory. CMake looks for programs on the build machine, and for everything else
# in the sysroot only; the cross toolchain finds the sysroot's headers and libraries by itself, and
# pkg-config is pointed at the sysroot, like that of the other packages. What it builds cannot run
# here, so the programs get no run-time path into the build tree, which the install would blank,
# leaving a gap as long as the path of the build directory.
cmake_toolchain_file() {
    cat > toolchain.cmake <<EOF
set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR $target_arch)
set(CMAKE_C_COMPILER $host-gcc)
set(CMAKE_CXX_COMPILER $host-g++)
set(CMAKE_FIND_ROOT_PATH $sysroot)
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
set(CMAKE_SKIP_BUILD_RPATH TRUE)
EOF
}
