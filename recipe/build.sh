#!/usr/bin/env bash

set -e

if [ ! -z ${LIBRARY_PREFIX+x} ]; then
    USE_PREFIX=$LIBRARY_PREFIX
else
    USE_PREFIX=$PREFIX
fi

if [[ "${target_platform}" == win-* ]]; then
  BLAS_LIB=( --with-blas-lib='${LIBRARY_PREFIX}/lib/mkl_rt.lib' )
  LAPACK_LIB=( --with-lapack-lib='' )
  EXTRA_FLAGS=( --enable-msvc=MD )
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
# in the MSVC install hook) with forward-slash paths (from the --with-blas-lib
# mkl_rt.lib path in COINUTILSLIB_LIBS_INSTALLED). rattler-build rejects files
# containing the build prefix in both forms, so normalize to forward slashes.
if [[ "${target_platform}" == win-* ]]; then
  sed -i 's|\\|/|g' "${USE_PREFIX}/share/coin/doc/CoinUtils/coinutils_addlibs.txt"
fi
