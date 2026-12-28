#!/usr/bin/env python3
import pathlib
import sys

ROM_SIZE_ALIGNMENT = 131072
CONSOLE_NAME_OFFSET = 0x100


def main():
    if len(sys.argv) != 2:
        raise SystemExit("Usage: check_mega_drive_rom.py <rom file>")
    rom = pathlib.Path(sys.argv[1]).read_bytes()
    if len(rom) == 0 or len(rom) % ROM_SIZE_ALIGNMENT != 0:
        raise SystemExit(f"ROM size {len(rom)} not a multiple of {ROM_SIZE_ALIGNMENT}.")
    console_name = rom[CONSOLE_NAME_OFFSET:CONSOLE_NAME_OFFSET + 4]
    if console_name != b"SEGA":
        raise SystemExit(f"ROM header at 0x100 reads {console_name!r}. Expected b'SEGA'.")
    print(f"ROM valid: {len(rom)} bytes")


if __name__ == "__main__":
    main()
