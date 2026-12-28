#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 2 ]; then
  echo "Usage: smoke_sgdk_tools.sh <tools archive> <work directory>" >&2
  exit 2
fi

archive_path="$1"
work_directory="$2"

rm -rf "${work_directory}/tools" "${work_directory}/sample"
mkdir -p "${work_directory}/tools" "${work_directory}/sample"
tar -xzf "${archive_path}" -C "${work_directory}/tools" --strip-components=1
tools_bin="${work_directory}/tools/bin"

cd "${work_directory}/sample"
printf '    org 0\nstart:\n    di\n    ld a, 42\n    jp start\n' > sample.s80
"${tools_bin}/sjasm" -q sample.s80 sample.o80 sample.lst
"${tools_bin}/bintos" sample.o80 sample.s
grep --quiet "0xF33E,0x2AC3,0x0000" sample.s

convsym_output="$("${tools_bin}/convsym" 2>&1 || true)"
xgmtool_output="$("${tools_bin}/xgmtool" 2>&1 || true)"
echo "${convsym_output}" | grep --quiet "ConvSym utility"
echo "${xgmtool_output}" | grep --quiet --ignore-case "xgmtool"
echo "Tools valid"
