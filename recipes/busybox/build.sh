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
package_name="busybox-${version}"
source_directory="${work_directory}/source"
package_directory="${work_directory}/${package_name}"

case "${platform}" in
  win32-x64)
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
  tar -xzf "${archive}" -C "${source_directory}" --strip-components=1
done

cd "${source_directory}"
make mingw64u_defconfig
make -j "${jobs}" busybox.exe

cp busybox.exe "${package_directory}/bin/"
while read -r applet; do
  cp busybox.exe "${package_directory}/bin/${applet}.exe"
done < "${recipe_directory}/applets.txt"

licence_directory="${package_directory}/share/licenses/busybox"
mkdir -p "${licence_directory}"
cp LICENSE AUTHORS "${licence_directory}/"
cp win32/resources/README "${licence_directory}/README.icons"
cp win32/resources/COPYING_CCBYSA3 "${licence_directory}/"

build_record_directory="${package_directory}/share/cartograph-toolchains/busybox"
mkdir -p "${build_record_directory}"
cp "${recipe_directory}/versions.json" "${recipe_directory}/build.sh" "${recipe_directory}/applets.txt" "${build_record_directory}/"

archive_path="${output_directory}/${package_name}-${platform}.tar.gz"
tar -czf "${archive_path}" -C "${work_directory}" "${package_name}"
echo "${archive_path}"
