#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 2 ]; then
  echo "Usage: smoke_sdcc.sh <sdcc archive> <work directory>" >&2
  exit 2
fi

archive_path="$1"
work_directory="$2"

rm -rf "${work_directory}/sdcc" "${work_directory}/sample"
mkdir -p "${work_directory}/sdcc" "${work_directory}/sample"
tar -xzf "${archive_path}" -C "${work_directory}/sdcc" --strip-components=1
export PATH="${work_directory}/sdcc/bin:${PATH}"

cd "${work_directory}/sample"
cat > sample.c <<'SOURCE'
#include <string.h>

static char buffer[16];

long scale(long value, long factor)
{
    return value * factor / 3;
}

void main(void)
{
    strcpy(buffer, "sample");
    buffer[8] = (char)scale(buffer[0], buffer[1]);
    for (;;) {
    }
}
SOURCE

for port in z80 sm83; do
  if ! sdcc "-m${port}" -o "sample-${port}.ihx" sample.c; then
    sdcc "-m${port}" --print-search-dirs >&2
    exit 1
  fi
  if [ "$(tail -n 1 "sample-${port}.ihx" | tr -d '\r')" != ":00000001FF" ]; then
    echo "Output for ${port} not valid." >&2
    exit 1
  fi
done

sdcc -mz80 -c -o sample.rel sample.c
sdar -rc sample.lib sample.rel
sdar -t sample.lib | grep --quiet "sample.rel"
makebin -s 32768 sample-z80.ihx sample.bin
if [ "$(wc -c < sample.bin | tr -d ' ')" -ne 32768 ]; then
  echo "Binary size not valid." >&2
  exit 1
fi
echo "Compiler valid"
