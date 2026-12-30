#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 2 ]; then
  echo "Usage: smoke_make.sh <make archive> <work directory>" >&2
  exit 2
fi

archive_path="$1"
work_directory="$2"

rm -rf "${work_directory}/make" "${work_directory}/sample"
mkdir -p "${work_directory}/make" "${work_directory}/sample"
tar -xzf "${archive_path}" -C "${work_directory}/make" --strip-components=1

cd "${work_directory}/sample"
printf 'result.txt:\n\techo built > result.txt\n' > Makefile
"${work_directory}/make/bin/make.exe" --version
"${work_directory}/make/bin/make.exe"
if [ "$(tr -d ' \r\n' < result.txt)" != "built" ]; then
  echo "Sample not built." >&2
  exit 1
fi
echo "Sample built."
