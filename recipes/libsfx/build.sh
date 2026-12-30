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
package_name="libsfx-${version}"
source_directory="${work_directory}/source"
package_directory="${work_directory}/${package_name}"

link_flags=""
executable_suffix=""
compiler="cc"
cmake_options=()
cc65_options=()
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
    executable_suffix=".exe"
    compiler="gcc"
    cmake_options+=("-G" "MSYS Makefiles")
    cc65_options+=("EXE_SUFFIX=.exe")
    jobs="$(nproc)"
    ;;
  *)
    echo "Platform ${platform} not supported." >&2
    exit 2
    ;;
esac

rm -rf "${source_directory}" "${package_directory}"
mkdir -p "${source_directory}" "${package_directory}/bin" "${output_directory}"

for archive in "${sources_directory}"/*.tar.gz; do
  tar -xzf "${archive}" -C "${source_directory}"
done

libsfx_source="$(echo "${source_directory}"/libSFX-*)"
cc65_source="$(echo "${source_directory}"/cc65-*)"
superfamicheck_source="$(echo "${source_directory}"/SuperFamicheck-*)"
superfamiconv_source="$(echo "${source_directory}"/SuperFamiconv-*)"
fmt_source="$(echo "${source_directory}"/fmt-*)"
brrtools_source="$(echo "${source_directory}"/BRRtools-*)"
lz4_source="$(echo "${source_directory}"/lz4-*)"

for patch_file in "${recipe_directory}/patches/${version}"/*.patch; do
  patch -p1 -d "${libsfx_source}" < "${patch_file}"
done

make -C "${cc65_source}/src" -j "${jobs}" LDFLAGS="${link_flags}" ${cc65_options[@]+"${cc65_options[@]}"}
cp "${cc65_source}/bin/ca65${executable_suffix}" "${cc65_source}/bin/ld65${executable_suffix}" "${package_directory}/bin/"

for program in superfamicheck superfamiconv; do
  program_source="${superfamicheck_source}"
  if [ "${program}" = "superfamiconv" ]; then
    program_source="${superfamiconv_source}"
  fi
  cmake -S "${program_source}" -B "${work_directory}/${program}" \
    ${cmake_options[@]+"${cmake_options[@]}"} \
    -DCMAKE_BUILD_TYPE=RelWithDebInfo \
    -DCMAKE_EXE_LINKER_FLAGS="${link_flags}" \
    -DFETCHCONTENT_FULLY_DISCONNECTED=ON \
    -DFETCHCONTENT_SOURCE_DIR_FMT="${fmt_source}"
  cmake --build "${work_directory}/${program}" --parallel "${jobs}"
  cp "${work_directory}/${program}/${program}${executable_suffix}" "${package_directory}/bin/"
done

make -C "${brrtools_source}" CC="${compiler}" FLAGS="--std=c99 -Wall -O3 ${link_flags}"
cp "${brrtools_source}/bin/brr_encoder${executable_suffix}" "${brrtools_source}/bin/brr_decoder${executable_suffix}" \
  "${brrtools_source}/bin/spc_decoder${executable_suffix}" "${package_directory}/bin/"

LDFLAGS="${link_flags}" make -C "${lz4_source}/programs" -j "${jobs}" CC="${compiler}" lz4
cp "${lz4_source}/programs/lz4${executable_suffix}" "${package_directory}/bin/"

strip "${package_directory}"/bin/*
cp "${libsfx_source}/tools/make_breakpoints" "${package_directory}/bin/"
chmod 755 "${package_directory}/bin/make_breakpoints"

cp -R "${libsfx_source}/include" "${libsfx_source}/examples" "${package_directory}/"
cp "${libsfx_source}/libSFX.make" "${libsfx_source}/README.md" "${libsfx_source}/LICENSE" "${package_directory}/"

licence_directory="${package_directory}/share/licenses"
mkdir -p "${licence_directory}/libsfx" "${licence_directory}/cc65" "${licence_directory}/superfamicheck" \
  "${licence_directory}/superfamiconv" "${licence_directory}/fmt" "${licence_directory}/brrtools" "${licence_directory}/lz4"
cp "${libsfx_source}/LICENSE" "${licence_directory}/libsfx/"
cp "${cc65_source}/LICENSE" "${licence_directory}/cc65/"
cp "${superfamicheck_source}/LICENSE" "${licence_directory}/superfamicheck/"
cp "${superfamicheck_source}/include/ezOptionParser/MIT-LICENSE" "${licence_directory}/superfamicheck/LICENSE.ezOptionParser"
cp "${superfamiconv_source}/LICENSE" "${licence_directory}/superfamiconv/"
cp "${superfamiconv_source}/include/LodePNG/LICENSE" "${licence_directory}/superfamiconv/LICENSE.LodePNG"
cp "${superfamiconv_source}/include/nlohmann/LICENSE.MIT" "${licence_directory}/superfamiconv/LICENSE.nlohmann"
cp "${fmt_source}/LICENSE" "${licence_directory}/fmt/"
cp "${brrtools_source}/README.md" "${licence_directory}/brrtools/"
cp "${lz4_source}/LICENSE" "${licence_directory}/lz4/"
cp "${lz4_source}/programs/COPYING" "${licence_directory}/lz4/COPYING.programs"
cp "${lz4_source}/lib/LICENSE" "${licence_directory}/lz4/LICENSE.lib"

build_record_directory="${package_directory}/share/cartograph-toolchains/libsfx"
mkdir -p "${build_record_directory}"
cp "${recipe_directory}/versions.json" "${recipe_directory}/build.sh" "${build_record_directory}/"
cp -R "${recipe_directory}/patches/${version}" "${build_record_directory}/patches"

archive_path="${output_directory}/${package_name}-${platform}.tar.gz"
COPYFILE_DISABLE=1 tar -czf "${archive_path}" -C "${work_directory}" "${package_name}"
echo "${archive_path}"
