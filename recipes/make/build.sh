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
package_name="make-${version}"
source_directory="${work_directory}/source"
package_directory="${work_directory}/${package_name}"

case "${platform}" in
  win32-*)
    jobs="$(nproc)"
    ;;
  *)
    echo "Platform ${platform} not supported." >&2
    exit 2
    ;;
esac

rm -rf "${source_directory}" "${package_directory}"
mkdir -p "${source_directory}" "${package_directory}/bin" "${output_directory}"
tar -xzf "${sources_directory}/make-${version}.tar.gz" -C "${source_directory}" --strip-components=1

cd "${source_directory}"
./configure --without-guile --disable-nls --disable-dependency-tracking CFLAGS="-O2 -std=gnu17" LDFLAGS="-static"
make -j "${jobs}"
cp make.exe "${package_directory}/bin/"
strip "${package_directory}/bin/make.exe"

licence_directory="${package_directory}/share/licenses/make"
mkdir -p "${licence_directory}"
cp COPYING AUTHORS "${licence_directory}/"

build_record_directory="${package_directory}/share/cartograph-toolchains/make"
mkdir -p "${build_record_directory}"
cp "${recipe_directory}/versions.json" "${recipe_directory}/build.sh" "${build_record_directory}/"

archive_path="${output_directory}/${package_name}-${platform}.tar.gz"
tar -czf "${archive_path}" -C "${work_directory}" "${package_name}"
echo "${archive_path}"
