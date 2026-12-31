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
package_name="sdcc-${version}"
install_prefix="/opt/cartograph/${package_name}"
source_directory="${work_directory}/source"
boost_directory="${work_directory}/boost"
stage_directory="${work_directory}/stage"
package_directory="${work_directory}/${package_name}"

link_flags=""
configure_options=()
case "${platform}" in
  darwin-*)
    export MACOSX_DEPLOYMENT_TARGET="11.0"
    jobs="$(sysctl -n hw.ncpu)"
    ;;
  linux-*)
    link_flags="-static-libgcc -static-libstdc++"
    jobs="$(nproc)"
    ;;
  win32-*)
    link_flags="-static"
    export PATH="${source_directory}/support/cpp/gcc:${PATH}"
    configure_options+=('sdccconf_h_dir_separator=\\')
    jobs="$(nproc)"
    ;;
  *)
    echo "Platform ${platform} not supported." >&2
    exit 2
    ;;
esac

rm -rf "${source_directory}" "${boost_directory}" "${stage_directory}" "${package_directory}"
mkdir -p "${source_directory}" "${boost_directory}" "${output_directory}"

tar -xjf "${sources_directory}"/sdcc-src-*.tar.bz2 -C "${source_directory}" --strip-components=1
boost_archive="$(echo "${sources_directory}"/boost_*.tar.bz2)"
boost_name="$(basename "${boost_archive}" .tar.bz2)"
tar -xjf "${boost_archive}" -C "${boost_directory}" --strip-components=1 "${boost_name}/boost" "${boost_name}/LICENSE_1_0.txt"

cd "${source_directory}"
./configure \
  --prefix="${install_prefix}" \
  --disable-mcs51-port --disable-z180-port --disable-r2k-port --disable-r2ka-port --disable-r3ka-port \
  --disable-r4k-port --disable-r5k-port --disable-r6k-port --disable-tlcs90-port --disable-ez80-port \
  --disable-z80n-port --disable-r800-port --disable-ds390-port --disable-ds400-port \
  --disable-pic14-port --disable-pic16-port --disable-hc08-port --disable-s08-port --disable-stm8-port \
  --disable-pdk13-port --disable-pdk14-port --disable-pdk15-port \
  --disable-mos6502-port --disable-mos65c02-port --disable-f8-port --disable-f8l-port \
  --disable-ucsim --disable-sdcdb --disable-non-free --without-zstd \
  CPPFLAGS="-I${boost_directory}" LDFLAGS="${link_flags}" ${configure_options[@]+"${configure_options[@]}"}
case "${platform}" in
  win32-*)
    make -j "${jobs}" sdcc-libs
    cp support/cpp/gcc/cpp.exe bin/sdcpp.exe
    ;;
esac
make -j "${jobs}"
make install DESTDIR="${stage_directory}"

mv "${stage_directory}${install_prefix}" "${package_directory}"
rm -rf "${package_directory}/share/doc" "${package_directory}/share/man" "${package_directory}/share/info"
for file in "${package_directory}"/bin/*; do
  if [ -f "${file}" ] && [ ! -L "${file}" ] && ! head -c 2 "${file}" | grep --quiet '#!'; then
    strip "${file}"
  fi
done

licence_directory="${package_directory}/share/licenses"
mkdir -p "${licence_directory}/sdcc" "${licence_directory}/sdbinutils" "${licence_directory}/boost"
cp "${source_directory}/COPYING" "${source_directory}/LICENSE" "${licence_directory}/sdcc/"
cp "${source_directory}/support/sdbinutils/COPYING" "${source_directory}/support/sdbinutils/COPYING3" "${licence_directory}/sdbinutils/"
cp "${boost_directory}/LICENSE_1_0.txt" "${licence_directory}/boost/"

build_record_directory="${package_directory}/share/cartograph-toolchains/sdcc"
mkdir -p "${build_record_directory}"
cp "${recipe_directory}/versions.json" "${recipe_directory}/build.sh" "${build_record_directory}/"

archive_path="${output_directory}/${package_name}-${platform}.tar.gz"
COPYFILE_DISABLE=1 tar -czf "${archive_path}" -C "${work_directory}" "${package_name}"
echo "${archive_path}"
