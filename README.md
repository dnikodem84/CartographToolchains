# Cartograph Toolchains

Native toolchain binaries for console SDKs, built by GitHub Actions from upstream source.

Each binary covers a platform that the SDK's own project does not publish. SDK releases that upstream already publishes are listed in the manifest by address, size and SHA-256. They are not copied here.

## Manifest

`toolchains.json` at the repository root lists every tool and SDK. The same file is attached to each release.

```json
{
  "format": 1,
  "serial": 1,
  "tools": [
    { "id": "m68k-elf-gcc", "version": "13.2.0", "revision": 1, "upstream": "https://…", "channel": "stable",
      "files": [ { "platform": "darwin-arm64", "url": "https://…", "size": 0, "sha256": "…", "strip": 1 } ] }
  ],
  "sdks": [
    { "id": "gbdk", "version": "4.6.0", "channel": "stable",
      "files": [ { "platform": "darwin-arm64", "url": "https://…", "size": 0, "sha256": "…", "strip": 1 } ] }
  ]
}
```

| Field | Meaning |
|---|---|
| `format` | 1. New fields are additive and optional within one format. A removed field or a changed meaning raises `format`. |
| `serial` | Integer. Rises by one each time the manifest content changes. |
| `platform` | `darwin-arm64`, `darwin-x64`, `linux-x64`, `linux-arm64`, `win32-x64` |
| `channel` | `stable`, `candidate` or `fork` |
| `revision` | Tools built here: build number of one upstream version. Rises when the build script or a patch changes. |
| `upstream` | Tools built here: address of the main source archive. Tools listed by upstream address: address of the upstream project. |
| `source` | SDK entries built here: address of the source commit |
| `strip` | Leading path components to drop when unpacking |
| `needs` | Optional. Other entries this one needs: `id`, optional `version` (absent: any version), optional `platforms` (absent: every platform) |

Archives are `.tar.gz` or `.zip`. Each unpacks into one top folder. Tool archives hold programs under `bin/`.

### Signed manifest

`toolchains.signed.json` holds the manifest text and an Ed25519 signature over it. Workflows write both files in one commit.

```json
{ "format": 1, "key": "…", "manifest": "…", "signature": "…" }
```

| Field | Meaning |
|---|---|
| `key` | First 16 hexadecimal digits of the SHA-256 of the public key in DER form |
| `manifest` | Exact text of `toolchains.json` |
| `signature` | Base64 of the 64-byte Ed25519 signature over the UTF-8 bytes of `manifest` |

Public key: `keys/manifest-signing.pub.pem`. Private key: Actions secret `MANIFEST_SIGNING_KEY` (PEM). With no public key in the repository, workflows skip signing. With a public key, a missing or different private key fails the workflow.

Check a signature: `python3 scripts/sign_manifest.py --verify`.

The signature covers the path from this repository to the reader. It does not cover a change to the workflows on `main`: a workflow holds the key.

`needs` is declared per version in `recipes/<id>/versions.json`, or per version or per file in `sdks/<id>.json` and `tools/<id>.json`. The manifest script rejects a need that names an id, version or platform the manifest does not hold. Versions recorded by Track upstream carry no `needs`.

## Tools

| Id | Contents | Platforms | Source |
|---|---|---|---|
| `busybox` | BusyBox for Windows FRP-6354: `busybox.exe`, with copies named `sh.exe`, `bash.exe` and 38 utilities listed in `recipes/busybox/applets.txt` | Windows x64 | `recipes/busybox` |
| `cc65` | cc65 2.19: compiler, assembler, linker, target libraries | macOS arm64 and x64, Linux x64 and arm64, Windows x64 | `recipes/cc65` |
| `devkitsms` | devkitSMS at commit `57927e3`: `makesms`, `makecvmc`, `ihx2sms`, `folder2c`, `assets2banks.py`, libraries, headers, examples | macOS arm64 and x64, Linux x64 and arm64, Windows x64 | `recipes/devkitsms` |
| `libsfx` | libSFX at commit `61b3ea9`: `ca65`, `ld65`, `superfamiconv`, `superfamicheck`, `brr_encoder`, `brr_decoder`, `spc_decoder`, `lz4`, `make_breakpoints`, `libSFX.make`, include files, examples | macOS arm64 and x64, Linux x64 and arm64, Windows x64 | `recipes/libsfx` |
| `make` | GNU Make 4.4.1 | Windows x64 | `recipes/make` |
| `m68k-elf-gcc` | GCC 13.2.0 (C, LTO, 68000 `libgcc`), binutils 2.40 | macOS arm64 and x64, Linux x64 and arm64 | `recipes/m68k-elf-gcc` |
| `sdcc` | SDCC 4.6.0: compiler, assemblers, linkers, `sdar`, `makebin`, libraries for `z80` and `sm83` | macOS arm64 and x64, Linux x64 and arm64, Windows x64 | `recipes/sdcc` |
| `sgdk-tools` | `sjasm`, `bintos`, `convsym`, `xgmtool` from SGDK 2.11 | macOS arm64 and x64, Linux x64 and arm64 | `recipes/sgdk-tools` |
| `temurin-jre` | Eclipse Temurin 21 Java runtime | macOS arm64 and x64, Linux x64 and arm64, Windows x64 | Upstream release archives, `tools/temurin-jre.json` |

GCC 13.2.0 matches the compiler in SGDK 2.11. `lib/libmd.a` in SGDK holds LTO objects compressed with Zstandard. GCC rejects LTO objects from another release series, and reads them only when built with Zstandard.

GMP, MPFR, MPC and Zstandard are linked statically. One patch from the GCC 13 release branch is applied (PR 111632, build failure with current libc++).

SGDK's source tree includes its Windows compiler and tools. `m68k-elf-gcc` and `sgdk-tools` have no Windows build here.

cc65 reads its libraries, headers and linker configurations from `CC65_HOME`. Set `CC65_HOME` to `share/cc65` inside the unpacked archive. One patch widens two code generator parameters from `unsigned long` to `uintptr_t`; they carry label name pointers, and `unsigned long` is 32 bits on 64-bit Windows.

SDCC is built with ports `z80` and `sm83` only. Simulators, debugger and non-free libraries are left out. SDCC finds its headers and libraries relative to `bin/`.

devkitSMS has no release tag newer than v1.2 (2022). The recipe pins one commit; the version is the commit date. Libraries `crt0`, `SMSlib`, `SGlib`, `PSGlib` and `MBMlib` are rebuilt from source with `sdcc` from `toolchains.json`. Upstream's prebuilt libraries do not link with SDCC 4.6.0. `assets2banks.py` needs Python 3. One patch makes `folder2c` test for regular files with `stat()`; MinGW's `struct dirent` has no `d_type`.

libSFX has no release tag. The recipe pins one commit; the version is the commit date. Each program is built from the commit that libSFX pins as a submodule. `ca65` and `ld65` come from cc65 commit `cc3c40c`, not from cc65 2.19. One patch changes `libSFX.make` to read programs from `bin/`. Projects need GNU `make`.

`temurin-jre` is not built or copied here. The manifest lists the release archives of [adoptium/temurin21-binaries](https://github.com/adoptium/temurin21-binaries) by address, size and SHA-256. Entries of this kind have no `revision`. `strip` is 3 on macOS and 1 elsewhere; after stripping, `bin/java` is at the top.

`make` is built for Windows only. macOS and Linux supply their own. `make.exe` runs recipe lines with `sh.exe` when one is on `PATH`, otherwise with `cmd.exe`. Makefiles that call `rm`, `mkdir -p` or shell scripts need a POSIX shell and core utilities. `busybox` supplies them.

`busybox` is built for Windows only, from [rmyorston/busybox-w32](https://github.com/rmyorston/busybox-w32) with its `mingw64u_defconfig`. `sh.exe` and `bash.exe` are BusyBox `ash` with part of the Bash syntax. Bash arrays are not supported; `make_breakpoints` in `libsfx` uses them. BusyBox holds its own `make` applet, which is not GNU Make. Set `BB_OVERRIDE_APPLETS=make` so that its shell runs `make.exe` from `PATH`.

## SDKs

| Id | Upstream | Files |
|---|---|---|
| `gbdk` | [gbdk-2020/gbdk-2020](https://github.com/gbdk-2020/gbdk-2020) | Release archives, 5 platforms |
| `pvsneslib` | [alekmaul/pvsneslib](https://github.com/alekmaul/pvsneslib) | Release archives: macOS arm64, Linux x64, Windows x64 |
| `sgdk` | [Stephane-D/SGDK](https://github.com/Stephane-D/SGDK) | Source archive of release tag |

SGDK resource tools need a Java runtime. `temurin-jre` under `tools` supplies one.

## Layout

| Path | Contents |
|---|---|
| `recipes/<id>/versions.json` | Versions, source addresses, SHA-256 of each source |
| `recipes/<id>/build.sh` | Build script |
| `recipes/<id>/patches/<version>/` | Patches applied to upstream source |
| `sdks/<id>.json` | Upstream SDK versions and tracking rules |
| `tools/<id>.json` | Tools listed by upstream address: versions and tracking rules |
| `published/<tag>.json` | Record of each tool release |
| `scripts/` | Source fetch, manifest and release scripts |
| `tests/` | Smoke tests |
| `toolchains.json` | Manifest, generated from `published/`, `tools/` and `sdks/` |
| `toolchains.signed.json` | Manifest text with its signature |
| `keys/manifest-signing.pub.pem` | Public key for the manifest signature |

## Workflows

| Workflow | Trigger | Action |
|---|---|---|
| Build tool | Manual | Builds one recipe version on each platform listed in its `versions.json`, runs its smoke test, optionally publishes a release on channel `stable` and updates the manifest |
| Build SGDK | Manual | Builds `libmd.a` and `libmd_debug.a` from a chosen SGDK repository and ref, optionally publishes on channel `fork` |
| Track upstream | Daily, 05:17 UTC | Records new GBDK-2020, PVSnesLib, SGDK and Temurin JRE versions on channel `stable` |
| Set channel | Manual | Moves one version between `candidate` and `stable` |
| Sign manifest | Push to `main` that changes the manifest, its inputs or `keys/` | Regenerates and signs the manifest |
| Check | Push, pull request | Verifies that `toolchains.json` matches its inputs and that the signed manifest verifies; lints scripts |

Build SGDK reads repository variables `SGDK_FORK_REPOSITORY` and `SGDK_FORK_REF` when its inputs are empty.

Linux builds run in a `manylinux_2_28` container. Minimum glibc: 2.28. macOS builds target macOS 11.0. Windows builds run in the MSYS2 UCRT64 environment of the `windows-2025` runner and link statically.

## Smoke tests

| Tool | Test |
|---|---|
| `cc65` | Builds a C source for target `nes` with `cl65`. Checks iNES header and ROM size. |
| `devkitsms` | Builds `examples/hello_sms` with `sdcc` and the packaged libraries. Converts with `ihx2sms` and `makesms`. Checks ROM size and `TMR SEGA` header. |
| `m68k-elf-gcc` | Builds `sample/basics/hello-world` from SGDK 2.11 against its `lib/libmd.a`. Checks ROM size and header. |
| `sdcc` | Compiles and links a C source for `z80` and `sm83`. Creates a library with `sdar` and a binary with `makebin`. |
| `sgdk-tools` | Assembles a Z80 source with `sjasm`, converts the output with `bintos`, starts `convsym` and `xgmtool`. |

## Local build

Requirements: C and C++ compiler, `make`, `python3`, zlib headers. `sdcc` also needs `bison` and `flex`. About 3 GB of free disk for `m68k-elf-gcc`.

```sh
python3 scripts/fetch_sources.py recipes/m68k-elf-gcc/versions.json 13.2.0 "$PWD/build/sources"
bash recipes/m68k-elf-gcc/build.sh 13.2.0 darwin-arm64 "$PWD/build/sources" "$PWD/build/work" "$PWD/build/output"
bash tests/smoke_m68k_elf_gcc.sh build/output/m68k-elf-gcc-13.2.0-darwin-arm64.tar.gz "$PWD/build/smoke"
```

The `m68k-elf-gcc` smoke test needs `java` on `PATH`. The `devkitsms` build and smoke test read the `sdcc` bin folder from `SDCC_BIN`; when unset, they download `sdcc` from `toolchains.json`.

## New version of a tool

1. Add an entry to `recipes/<id>/versions.json` with source addresses and SHA-256 values.
2. Raise `revision` when rebuilding an existing version.
3. Run Build tool with `publish` enabled.

## Licences

Each archive holds the licence texts of its contents under `share/licenses/` and its build script, source list and patches under `share/cartograph-toolchains/`.

| Component | Licence |
|---|---|
| GCC | GPL-3.0-or-later with GCC Runtime Library Exception 3.1 |
| binutils | GPL-3.0-or-later |
| GMP | LGPL-3.0-or-later or GPL-2.0-or-later |
| MPFR, MPC | LGPL-3.0-or-later |
| Zstandard | BSD-3-Clause or GPL-2.0-only |
| cc65 | Zlib |
| SDCC compiler | GPL-2.0-or-later |
| SDCC libraries | GPL-2.0-or-later with linking exception |
| sdbinutils | GPL-3.0-or-later |
| Boost (headers compiled into SDCC) | BSL-1.0 |
| devkitSMS tools and libraries | Unlicense |
| devkitSMS `crt0` | GPL-2.0-or-later with linking exception |
| libSFX, SuperFamicheck, SuperFamiconv, fmt, nlohmann/json, ezOptionParser | MIT |
| LodePNG | Zlib |
| BRRtools | No licence file. Its `README.md` permits redistribution and is shipped as the notice. |
| lz4 program | GPL-2.0-or-later |
| lz4 library | BSD-2-Clause |
| sjasm | zlib-style licence |
| GNU Make | GPL-3.0-or-later |
| BusyBox for Windows | GPL-2.0-only |
| BusyBox for Windows icons | CC-BY-SA-3.0-US |
| convsym, bintos, xgmtool | MIT |

Source for every binary: the addresses in `recipes/<id>/versions.json`, plus the patches and build script in the same folder at the release tag.
