#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 4 ]; then
  echo "Usage: build_sgdk.sh <SGDK source directory> <version> <work directory> <output directory>" >&2
  exit 2
fi

sgdk_source_directory="$(cd "$1" && pwd)"
version="$2"
work_directory="$3"
output_directory="$4"

repository_directory="$(cd "$(dirname "$0")/.." && pwd)"
package_name="sgdk-${version}"
package_directory="${work_directory}/${package_name}"

for program in m68k-elf-gcc m68k-elf-ar sjasm bintos java; do
  if ! command -v "${program}" > /dev/null; then
    echo "${program} not found on PATH." >&2
    exit 1
  fi
done

rm -rf "${package_directory}"
mkdir -p "${package_directory}" "${output_directory}"
(cd "${sgdk_source_directory}" && tar -cf - --exclude .git --exclude out .) | tar -xf - -C "${package_directory}"

cd "${package_directory}"
rm -f lib/libmd.a lib/libmd_debug.a
make -f makelib.gen release
make -f makelib.gen debug
rm -rf out

sample_directory="${work_directory}/hello-world"
rm -rf "${sample_directory}"
cp -R "${package_directory}/sample/basics/hello-world" "${sample_directory}"
(cd "${sample_directory}" && rm -rf out && make -f "${package_directory}/makefile.gen" release)
python3 "${repository_directory}/tests/check_mega_drive_rom.py" "${sample_directory}/out/rom.bin"

archive_path="${output_directory}/${package_name}.tar.gz"
COPYFILE_DISABLE=1 tar -czf "${archive_path}" -C "${work_directory}" "${package_name}"
echo "${archive_path}"
