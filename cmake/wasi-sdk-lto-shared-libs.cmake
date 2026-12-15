# Script run with `cmake -DSYSROOT=<sysroot> -P` after the sysroot's libraries
# are built.
#
# With `-flto`, clang searches `<dir>/llvm-lto/<llvm-version>` before `<dir>`
# for libraries, but the LTO builds only produce static libraries. wasm-ld
# looks for `libc.so` and then `libc.a` in each directory in turn, so a dynamic
# link such as `-flto -shared` would find the static LTO `libc.a` before the
# `libc.so` next to it and link libc statically into the module.
#
# Link each shared library into the LTO directories next to it so that dynamic
# links find it first. Static links are unaffected since wasm-ld doesn't
# consider `.so` files for them. The links are relative symlinks, except on
# Windows hosts, where creating symlinks may need extra privileges, so copies
# are used instead. This matches `wasi_sdk_add_tarball`, which keeps symlinks
# on non-Windows hosts and copies their contents on Windows.

if(NOT SYSROOT)
  message(FATAL_ERROR "SYSROOT must be set")
endif()

file(GLOB lto_dirs LIST_DIRECTORIES true
  "${SYSROOT}/lib/*/llvm-lto/*"
  "${SYSROOT}/lib/*/*/llvm-lto/*")

foreach(lto_dir IN LISTS lto_dirs)
  if(NOT IS_DIRECTORY "${lto_dir}")
    continue()
  endif()
  get_filename_component(lib_dir "${lto_dir}/../.." ABSOLUTE)
  file(GLOB shared_libs "${lib_dir}/*.so")
  foreach(lib IN LISTS shared_libs)
    get_filename_component(name "${lib}" NAME)
    if(CMAKE_HOST_WIN32)
      file(COPY_FILE "${lib}" "${lto_dir}/${name}" ONLY_IF_DIFFERENT)
    else()
      file(CREATE_LINK "../../${name}" "${lto_dir}/${name}" SYMBOLIC)
    endif()
  endforeach()
endforeach()
