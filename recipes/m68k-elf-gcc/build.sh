#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 5 ]; then
  echo "Usage: build.sh <version> <platform> <sources directory> <work directory> <output directory>" >&2
  exit 2
fi

version="$1"
platform="$2"
sources_directory="$3"
work_directory="$4"
output_directory="$5"

recipe_directory="$(cd "$(dirname "$0")" && pwd)"
target="m68k-elf"
package_name="m68k-elf-gcc-${version}"
install_prefix="/opt/cartograph/${package_name}"
stage_directory="${work_directory}/stage"
source_directory="${work_directory}/source"
jobs="$(getconf _NPROCESSORS_ONLN)"

host_options=()
case "${platform}" in
  darwin-*)
    export MACOSX_DEPLOYMENT_TARGET="11.0"
    ;;
  linux-*)
    host_options+=("--with-static-standard-libraries")
    ;;
  *)
    echo "Platform ${platform} not supported." >&2
    exit 2
    ;;
esac

rm -rf "${stage_directory}" "${source_directory}" "${work_directory}/dependencies" "${work_directory}/build-binutils" "${work_directory}/build-gcc"
mkdir -p "${stage_directory}" "${source_directory}" "${output_directory}"

for archive in "${sources_directory}"/*.tar.*; do
  tar -xf "${archive}" -C "${source_directory}"
done

binutils_source="$(echo "${source_directory}"/binutils-*)"
gcc_source="$(echo "${source_directory}"/gcc-*)"
gmp_source="$(echo "${source_directory}"/gmp-*)"
mpfr_source="$(echo "${source_directory}"/mpfr-*)"
mpc_source="$(echo "${source_directory}"/mpc-*)"
zstd_source="$(echo "${source_directory}"/zstd-*)"
dependencies_directory="${work_directory}/dependencies"

patches_directory="${recipe_directory}/patches/${version}"
for component in gcc binutils; do
  if [ -d "${patches_directory}/${component}" ]; then
    for patch_file in "${patches_directory}/${component}"/*.patch; do
      patch -p1 -d "$(echo "${source_directory}/${component}"-*)" < "${patch_file}"
    done
  fi
done

ln -s "${gmp_source}" "${gcc_source}/gmp"
ln -s "${mpfr_source}" "${gcc_source}/mpfr"
ln -s "${mpc_source}" "${gcc_source}/mpc"

make -C "${zstd_source}/lib" -j "${jobs}" install-static install-includes PREFIX="${dependencies_directory}"

mkdir "${work_directory}/build-binutils"
cd "${work_directory}/build-binutils"
"${binutils_source}/configure" \
  --target="${target}" \
  --prefix="${install_prefix}" \
  --disable-nls \
  --disable-werror \
  --disable-gprofng \
  --enable-lto \
  --enable-plugins \
  --with-system-zlib \
  --without-zstd \
  ${host_options[@]+"${host_options[@]}"}
make -j "${jobs}" MAKEINFO=true
make install-strip DESTDIR="${stage_directory}" MAKEINFO=true

export PATH="${stage_directory}${install_prefix}/bin:${PATH}"

mkdir "${work_directory}/build-gcc"
cd "${work_directory}/build-gcc"
"${gcc_source}/configure" \
  --target="${target}" \
  --prefix="${install_prefix}" \
  --with-build-time-tools="${stage_directory}${install_prefix}/${target}/bin" \
  --with-pkgversion="Cartograph Toolchains" \
  --enable-languages=c \
  --with-cpu=m68000 \
  --without-headers \
  --with-newlib \
  --disable-multilib \
  --disable-shared \
  --disable-threads \
  --disable-tls \
  --disable-libssp \
  --disable-libquadmath \
  --disable-libgomp \
  --disable-libatomic \
  --disable-nls \
  --enable-lto \
  --with-system-zlib \
  --with-zstd="${dependencies_directory}" \
  --without-isl \
  ${host_options[@]+"${host_options[@]}"}
make -j "${jobs}" MAKEINFO=true all-gcc all-target-libgcc
make install-strip-gcc install-target-libgcc DESTDIR="${stage_directory}" MAKEINFO=true

package_directory="${work_directory}/${package_name}"
rm -rf "${package_directory}"
mv "${stage_directory}${install_prefix}" "${package_directory}"
rm -rf "${package_directory}/share/info" "${package_directory}/share/man"

licence_directory="${package_directory}/share/licenses"
mkdir -p "${licence_directory}/gcc" "${licence_directory}/binutils" "${licence_directory}/gmp" "${licence_directory}/mpfr" "${licence_directory}/mpc" "${licence_directory}/zstd"
cp "${gcc_source}"/COPYING "${gcc_source}"/COPYING3 "${gcc_source}"/COPYING.LIB "${gcc_source}"/COPYING3.LIB "${gcc_source}"/COPYING.RUNTIME "${licence_directory}/gcc/"
cp "${binutils_source}"/COPYING "${binutils_source}"/COPYING3 "${binutils_source}"/COPYING.LIB "${binutils_source}"/COPYING3.LIB "${licence_directory}/binutils/"
cp "${gmp_source}"/COPYING "${gmp_source}"/COPYINGv2 "${gmp_source}"/COPYINGv3 "${gmp_source}"/COPYING.LESSERv3 "${licence_directory}/gmp/"
cp "${mpfr_source}"/COPYING "${mpfr_source}"/COPYING.LESSER "${licence_directory}/mpfr/"
cp "${mpc_source}"/COPYING.LESSER "${licence_directory}/mpc/"
cp "${zstd_source}"/LICENSE "${zstd_source}"/COPYING "${licence_directory}/zstd/"

build_record_directory="${package_directory}/share/cartograph-toolchains/m68k-elf-gcc"
mkdir -p "${build_record_directory}"
cp "${recipe_directory}/versions.json" "${recipe_directory}/build.sh" "${build_record_directory}/"
if [ -d "${patches_directory}" ]; then
  cp -R "${patches_directory}" "${build_record_directory}/patches"
fi

archive_path="${output_directory}/${package_name}-${platform}.tar.gz"
COPYFILE_DISABLE=1 tar -czf "${archive_path}" -C "${work_directory}" "${package_name}"
echo "${archive_path}"
