#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 2 ]; then
  echo "Usage: smoke_cc65.sh <cc65 archive> <work directory>" >&2
  exit 2
fi

archive_path="$1"
work_directory="$2"

rm -rf "${work_directory}/cc65" "${work_directory}/sample"
mkdir -p "${work_directory}/cc65" "${work_directory}/sample"
tar -xzf "${archive_path}" -C "${work_directory}/cc65" --strip-components=1
export CC65_HOME="${work_directory}/cc65/share/cc65"
tools_bin="${work_directory}/cc65/bin"
export PATH="${tools_bin}:${PATH}"

cd "${work_directory}/sample"
cat > sample.c <<'SOURCE'
#include <conio.h>

void main(void)
{
    cputs("NES");
    while (1) {
    }
}
SOURCE
"${tools_bin}/cl65" --target nes -O -o sample.nes sample.c

header="$(head -c 4 sample.nes | od -An -tx1 | tr -d ' \n')"
size="$(wc -c < sample.nes | tr -d ' ')"
if [ "${header}" != "4e45531a" ] || [ "${size}" -ne 40976 ]; then
  echo "ROM not valid. Header ${header}, size ${size}." >&2
  exit 1
fi
echo "ROM valid. Size ${size} bytes."
