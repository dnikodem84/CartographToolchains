#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 2 ]; then
  echo "Usage: smoke_libsfx.sh <libsfx archive> <work directory>" >&2
  exit 2
fi

archive_path="$1"
work_directory="$2"

rm -rf "${work_directory}/libsfx"
mkdir -p "${work_directory}/libsfx"
tar -xzf "${archive_path}" -C "${work_directory}/libsfx" --strip-components=1

cd "${work_directory}/libsfx/examples/Hello"
make

header_title="$(dd if=Hello.sfc bs=1 skip=32704 count=21 2>/dev/null | tr -d '\0')"
size="$(wc -c < Hello.sfc | tr -d ' ')"
if [ "${size}" -lt 32768 ] || [ $((size % 32768)) -ne 0 ]; then
  echo "ROM not valid. Size ${size}." >&2
  exit 1
fi
echo "ROM valid. Size ${size} bytes. Title \"${header_title}\"."
