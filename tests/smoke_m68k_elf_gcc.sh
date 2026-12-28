#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 2 ]; then
  echo "Usage: smoke_m68k_elf_gcc.sh <toolchain archive> <work directory>" >&2
  exit 2
fi

archive_path="$1"
work_directory="$2"
repository_directory="$(cd "$(dirname "$0")/.." && pwd)"

sgdk_url="https://github.com/Stephane-D/SGDK/archive/refs/tags/v2.11.tar.gz"
sgdk_sha256="5d34596cfe8ebdfb606a1d17ba0028eab8eb003dc1402902a4f2181b1a80467c"

rm -rf "${work_directory}/toolchain" "${work_directory}/sgdk"
mkdir -p "${work_directory}/toolchain" "${work_directory}/sgdk"

tar -xzf "${archive_path}" -C "${work_directory}/toolchain" --strip-components=1
toolchain_bin="${work_directory}/toolchain/bin"

"${toolchain_bin}/m68k-elf-gcc" --version
"${toolchain_bin}/m68k-elf-ld" --version
"${toolchain_bin}/m68k-elf-gcc" -m68000 -print-libgcc-file-name

sgdk_archive="${work_directory}/sgdk.tar.gz"
if [ ! -f "${sgdk_archive}" ]; then
  curl --fail --silent --show-error --location --output "${sgdk_archive}" "${sgdk_url}"
fi
python3 "${repository_directory}/scripts/check_sha256.py" "${sgdk_archive}" "${sgdk_sha256}"
tar -xzf "${sgdk_archive}" -C "${work_directory}/sgdk" --strip-components=1

sample_directory="${work_directory}/sgdk/sample/basics/hello-world"
cd "${sample_directory}"
PATH="${toolchain_bin}:${PATH}" make -f "${work_directory}/sgdk/makefile.gen" release

python3 "${repository_directory}/tests/check_mega_drive_rom.py" "${sample_directory}/out/rom.bin"
