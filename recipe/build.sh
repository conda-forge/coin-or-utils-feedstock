#!/usr/bin/env bash

set -e

if [ ! -z ${LIBRARY_PREFIX+x} ]; then
    USE_PREFIX=$LIBRARY_PREFIX
else
    USE_PREFIX=$PREFIX
fi

if [[ "${target_platform}" == win-* ]]; then
  BLAS_LIB=( --with-blas-lib='${LIBRARY_PREFIX}/lib/blas.lib' )
  LAPACK_LIB=( --with-lapack-lib='${LIBRARY_PREFIX}/lib/lapack.lib' )
  EXTRA_FLAGS=( --enable-msvc=MD )
  # Without a Fortran compiler, configure leaves F77_FUNC undefined and
  # CoinUtilsConfig.h falls back to uppercase names (DAXPY, DGETRF), but the
  # netlib DLLs export lowercase names with a trailing underscore
  # (daxpy_, dgetrf_), so select the lowercase-underscore fallback instead.
  sed -i 's/^#if 1$/#if 0/' CoinUtils/src/CoinUtilsConfig.h
else
  # Get an updated config.sub and config.guess (for mac arm and lnx aarch64)
  cp $BUILD_PREFIX/share/gnuconfig/config.* ./CoinUtils 
  cp $BUILD_PREFIX/share/gnuconfig/config.* .
  BLAS_LIB=( --with-blas-lib='-L${PREFIX}/lib -lblas' )
  LAPACK_LIB=( --with-lapack-lib='-L${PREFIX}/lib -llapack' )
  EXTRA_FLAGS=()
fi

./configure \
  --prefix="${USE_PREFIX}" \
  --exec-prefix="${USE_PREFIX}" \
  "${BLAS_LIB[@]}" \
  "${LAPACK_LIB[@]}" \
  "${EXTRA_FLAGS[@]}" || cat CoinUtils/config.log

make -j "${CPU_COUNT}"

if [[ "${CONDA_BUILD_CROSS_COMPILATION:-}" != "1" || "${CROSSCOMPILING_EMULATOR}" != "" ]]; then
  make test
fi

make install

# coinutils_addlibs.txt mixes a backslash prefix (from `$(CYGPATH_W) @abs_lib_dir@`
# in the MSVC install hook) with forward-slash paths (from the --with-*-lib
# blas.lib/lapack.lib paths in COINUTILSLIB_LIBS_INSTALLED). rattler-build rejects files
# containing the build prefix in both forms, so normalize to forward slashes.
if [[ "${target_platform}" == win-* ]]; then
  sed -i 's|\\|/|g' "${USE_PREFIX}/share/coin/doc/CoinUtils/coinutils_addlibs.txt"
fi
