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
package_name="sgdk-tools-${version}"
source_directory="${work_directory}/source"
package_directory="${work_directory}/${package_name}"

link_options=()
case "${platform}" in
  darwin-*)
    export MACOSX_DEPLOYMENT_TARGET="11.0"
    ;;
  linux-*)
    link_options+=("-static-libgcc" "-static-libstdc++")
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

tools_directory="${source_directory}/tools"

cc -O2 -o "${package_directory}/bin/bintos" "${tools_directory}"/bintos/src/*.c \
  ${link_options[@]+"${link_options[@]}"}

cc -O2 -o "${package_directory}/bin/xgmtool" "${tools_directory}"/xgmtool/src/*.c -lm \
  ${link_options[@]+"${link_options[@]}"}

c++ -O2 -Wno-write-strings -DMAX_PATH=MAXPATHLEN -o "${package_directory}/bin/sjasm" "${tools_directory}"/sjasm/src/*.cpp \
  ${link_options[@]+"${link_options[@]}"}

c++ -std=c++20 -O2 -I"${tools_directory}/convsym/include" -o "${package_directory}/bin/convsym" "${tools_directory}/convsym/src/main.cpp" \
  ${link_options[@]+"${link_options[@]}"}

strip "${package_directory}"/bin/*

licence_directory="${package_directory}/share/licenses"
mkdir -p "${licence_directory}/sgdk" "${licence_directory}/sjasm" "${licence_directory}/convsym"
cp "${source_directory}/license.txt" "${licence_directory}/sgdk/"
cp "${tools_directory}/sjasm/LICENSE.txt" "${licence_directory}/sjasm/"
cp "${tools_directory}/convsym/LICENCE.txt" "${licence_directory}/convsym/"

build_record_directory="${package_directory}/share/cartograph-toolchains/sgdk-tools"
mkdir -p "${build_record_directory}"
cp "${recipe_directory}/versions.json" "${recipe_directory}/build.sh" "${build_record_directory}/"

archive_path="${output_directory}/${package_name}-${platform}.tar.gz"
COPYFILE_DISABLE=1 tar -czf "${archive_path}" -C "${work_directory}" "${package_name}"
echo "${archive_path}"
