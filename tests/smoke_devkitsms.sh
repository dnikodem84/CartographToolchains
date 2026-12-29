#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 2 ]; then
  echo "Usage: smoke_devkitsms.sh <devkitsms archive> <work directory>" >&2
  echo "Environment: SDCC_BIN (sdcc bin directory) or PLATFORM (sdcc fetched from toolchains.json)." >&2
  exit 2
fi

archive_path="$1"
work_directory="$2"
repository_directory="$(cd "$(dirname "$0")/.." && pwd)"

rm -rf "${work_directory}/devkitsms" "${work_directory}/sdcc"
mkdir -p "${work_directory}/devkitsms"
tar -xzf "${archive_path}" -C "${work_directory}/devkitsms" --strip-components=1

sdcc_bin="${SDCC_BIN:-}"
if [ -z "${sdcc_bin}" ]; then
  sdcc_bin="$(python3 "${repository_directory}/scripts/fetch_manifest_file.py" sdcc "${PLATFORM}" "${work_directory}/sdcc")"
fi
export PATH="${work_directory}/devkitsms/bin:${sdcc_bin}:${PATH}"

cd "${work_directory}/devkitsms/examples/hello_sms"
make
makesms hello.ihx hello-makesms.sms

for rom in hello.sms hello-makesms.sms; do
  size="$(wc -c < "${rom}" | tr -d ' ')"
  header="$(dd if="${rom}" bs=1 skip=32752 count=8 2>/dev/null)"
  if [ "${header}" != "TMR SEGA" ] || [ "$((size % 16384))" -ne 0 ]; then
    echo "${rom} not valid. Size ${size}." >&2
    exit 1
  fi
done
echo "ROM valid. Size ${size} bytes."
