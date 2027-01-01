#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 5 ]; then
  echo "Usage: build.sh <version> <platform> <sources directory> <work directory> <output directory>" >&2
  echo "Environment: SDCC_BIN (sdcc bin directory). Unset: sdcc fetched from toolchains.json." >&2
  exit 2
fi

version="$1"
platform="$2"
sources_directory="$3"
work_directory="$4"
output_directory="$5"

recipe_directory="$(cd "$(dirname "$0")" && pwd)"
package_name="devkitsms-${version}"
source_directory="${work_directory}/source"
package_directory="${work_directory}/${package_name}"

link_options=()
compiler="cc"
case "${platform}" in
  darwin-*)
    export MACOSX_DEPLOYMENT_TARGET="11.0"
    ;;
  linux-*)
    link_options+=("-static-libgcc")
    ;;
  win32-*)
    link_options+=("-static")
    compiler="gcc"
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

for patch_file in "${recipe_directory}/patches/${version}"/*.patch; do
  patch -p1 -d "${source_directory}" < "${patch_file}"
done

tools_directory="${source_directory}/tools"
for tool in makesms makecvmc legacy/ihx2sms legacy/folder2c; do
  name="$(basename "${tool}")"
  "${compiler}" -O2 -o "${package_directory}/bin/${name}" "${tools_directory}/${tool}/src/${name}.c" \
    ${link_options[@]+"${link_options[@]}"}
done
strip "${package_directory}"/bin/*
install -m 0755 "${tools_directory}/assets2banks/src/assets2banks.py" "${package_directory}/bin/assets2banks.py"

sdcc_bin="${SDCC_BIN:-}"
if [ -z "${sdcc_bin}" ]; then
  sdcc_bin="$(python3 "${recipe_directory}/../../scripts/fetch_manifest_file.py" sdcc "${platform}" "${work_directory}/sdcc")"
fi
export PATH="${sdcc_bin}:${PATH}"

for folder in crt0 SMSlib SGlib PSGlib; do
  rm -f "${source_directory}/${folder}"/*.rel "${source_directory}/${folder}"/*.lib
  make -C "${source_directory}/${folder}/src"
  for built in "${source_directory}/${folder}/src"/crt0_*.rel "${source_directory}/${folder}/src"/*.lib; do
    if [ -f "${built}" ]; then
      mv "${built}" "${source_directory}/${folder}/"
    fi
  done
  find "${source_directory}/${folder}/src" -type f \( -name '*.rel' -o -name '*.asm' -o -name '*.lst' -o -name '*.sym' \) -delete
done
rm -f "${source_directory}/MBMlib/MBMlib.rel"
(cd "${source_directory}/MBMlib/src" && sdcc -c -mz80 --max-allocs-per-node 100000 -o ../MBMlib.rel MBMlib.c)
find "${source_directory}/MBMlib" -type f \( -name '*.asm' -o -name '*.lst' -o -name '*.sym' \) -delete

for folder in crt0 SMSlib SGlib PSGlib MBMlib examples; do
  cp -R "${source_directory}/${folder}" "${package_directory}/${folder}"
done
cp "${source_directory}/README.md" "${source_directory}/LICENSES.txt" "${package_directory}/"

licence_directory="${package_directory}/share/licenses/devkitsms"
mkdir -p "${licence_directory}"
cp "${source_directory}/LICENSES.txt" "${licence_directory}/"
cp "${source_directory}/crt0/COPYING.txt" "${licence_directory}/crt0-COPYING.txt"
cp "${source_directory}/SMSlib/LICENSE" "${licence_directory}/UNLICENSE.txt"

build_record_directory="${package_directory}/share/cartograph-toolchains/devkitsms"
mkdir -p "${build_record_directory}"
cp "${recipe_directory}/versions.json" "${recipe_directory}/build.sh" "${build_record_directory}/"
cp -R "${recipe_directory}/patches/${version}" "${build_record_directory}/patches"

archive_path="${output_directory}/${package_name}-${platform}.tar.gz"
COPYFILE_DISABLE=1 tar -czf "${archive_path}" -C "${work_directory}" "${package_name}"
echo "${archive_path}"
