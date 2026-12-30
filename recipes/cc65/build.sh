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
package_name="cc65-${version}"
install_prefix="/opt/cartograph/${package_name}"
source_directory="${work_directory}/source"
stage_directory="${work_directory}/stage"
package_directory="${work_directory}/${package_name}"

link_flags=""
make_options=()
case "${platform}" in
  darwin-*)
    export MACOSX_DEPLOYMENT_TARGET="11.0"
    jobs="$(sysctl -n hw.ncpu)"
    ;;
  linux-*)
    link_flags="-static-libgcc"
    jobs="$(nproc)"
    ;;
  win32-*)
    link_flags="-static"
    make_options+=("EXE_SUFFIX=.exe")
    jobs="$(nproc)"
    ;;
  *)
    echo "Platform ${platform} not supported." >&2
    exit 2
    ;;
esac

rm -rf "${source_directory}" "${stage_directory}" "${package_directory}"
mkdir -p "${source_directory}" "${output_directory}"

for archive in "${sources_directory}"/*.tar.gz; do
  tar -xzf "${archive}" -C "${source_directory}" --strip-components=1
done

for patch_file in "${recipe_directory}/patches/${version}"/*.patch; do
  patch -p1 -d "${source_directory}" < "${patch_file}"
done

cd "${source_directory}"
make -j "${jobs}" PREFIX="${install_prefix}" LDFLAGS="${link_flags}" ${make_options[@]+"${make_options[@]}"} bin
make -j "${jobs}" PREFIX="${install_prefix}" ${make_options[@]+"${make_options[@]}"} lib
make PREFIX="${install_prefix}" DESTDIR="${stage_directory}" ${make_options[@]+"${make_options[@]}"} install

mv "${stage_directory}${install_prefix}" "${package_directory}"
rm -rf "${package_directory}/share/doc"
strip "${package_directory}"/bin/*

licence_directory="${package_directory}/share/licenses/cc65"
mkdir -p "${licence_directory}"
cp "${source_directory}/LICENSE" "${licence_directory}/"

build_record_directory="${package_directory}/share/cartograph-toolchains/cc65"
mkdir -p "${build_record_directory}"
cp "${recipe_directory}/versions.json" "${recipe_directory}/build.sh" "${build_record_directory}/"
cp -R "${recipe_directory}/patches/${version}" "${build_record_directory}/patches"

archive_path="${output_directory}/${package_name}-${platform}.tar.gz"
COPYFILE_DISABLE=1 tar -czf "${archive_path}" -C "${work_directory}" "${package_name}"
echo "${archive_path}"
