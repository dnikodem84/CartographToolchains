#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 2 ]; then
  echo "Usage: smoke_busybox.sh <busybox archive> <work directory>" >&2
  exit 2
fi

archive_path="$1"
work_directory="$2"

rm -rf "${work_directory}/busybox" "${work_directory}/sample"
mkdir -p "${work_directory}/busybox" "${work_directory}/sample"
tar -xzf "${archive_path}" -C "${work_directory}/busybox" --strip-components=1
tools_bin="${work_directory}/busybox/bin"

cd "${work_directory}/sample"
"${tools_bin}/busybox.exe" | head -n 1
"${tools_bin}/mkdir.exe" -p one/two
"${tools_bin}/sh.exe" -c 'echo built > one/two/result.txt'
"${tools_bin}/bash.exe" -c '[[ "$(cat one/two/result.txt)" == built ]]'
"${tools_bin}/rm.exe" -r one
if [ -e one ]; then
  echo "Folder not removed." >&2
  exit 1
fi
echo "Shell and utilities run."
