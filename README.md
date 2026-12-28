# Cartograph Toolchains

Native toolchain binaries for console SDKs, built by GitHub Actions from upstream source.

Each binary covers a platform that the SDK's own project does not publish. SDK releases that upstream already publishes are listed in the manifest by address, size and SHA-256. They are not copied here.

## Manifest

`toolchains.json` at the repository root lists every tool and SDK. The same file is attached to each release.

```json
{
  "format": 1,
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
| `platform` | `darwin-arm64`, `darwin-x64`, `linux-x64`, `linux-arm64`, `win32-x64` |
| `channel` | `stable`, `candidate` or `fork` |
| `revision` | Build number of one upstream version. Rises when the build script or a patch changes. |
| `upstream` | Address of the main source archive |
| `source` | SDK entries built here: address of the source commit |
| `strip` | Leading path components to drop when unpacking |

Archives are `.tar.gz` or `.zip`. Each unpacks into one top folder. Tool archives hold programs under `bin/`.

## Tools

| Id | Contents | Platforms | Source |
|---|---|---|---|
| `m68k-elf-gcc` | GCC 13.2.0 (C, LTO, 68000 `libgcc`), binutils 2.40 | macOS arm64 and x64, Linux x64 and arm64 | `recipes/m68k-elf-gcc` |
| `sgdk-tools` | `sjasm`, `bintos`, `convsym`, `xgmtool` from SGDK 2.11 | macOS arm64 and x64, Linux x64 and arm64 | `recipes/sgdk-tools` |

GCC 13.2.0 matches the compiler in SGDK 2.11. `lib/libmd.a` in SGDK holds LTO objects compressed with Zstandard. GCC rejects LTO objects from another release series, and reads them only when built with Zstandard.

GMP, MPFR, MPC and Zstandard are linked statically. One patch from the GCC 13 release branch is applied (PR 111632, build failure with current libc++).

SGDK's Windows release includes its own compiler. No Windows build is made here.

## SDKs

| Id | Upstream | Files |
|---|---|---|
| `gbdk` | [gbdk-2020/gbdk-2020](https://github.com/gbdk-2020/gbdk-2020) | Release archives, 5 platforms |
| `pvsneslib` | [alekmaul/pvsneslib](https://github.com/alekmaul/pvsneslib) | Release archives: macOS arm64, Linux x64, Windows x64 |
| `sgdk` | [Stephane-D/SGDK](https://github.com/Stephane-D/SGDK) | Source archive of release tag |

SGDK resource tools need a Java runtime. None is listed here.

## Layout

| Path | Contents |
|---|---|
| `recipes/<id>/versions.json` | Versions, source addresses, SHA-256 of each source |
| `recipes/<id>/build.sh` | Build script |
| `recipes/<id>/patches/<version>/` | Patches applied to upstream source |
| `sdks/<id>.json` | Upstream SDK versions and tracking rules |
| `published/<tag>.json` | Record of each tool release |
| `scripts/` | Source fetch, manifest and release scripts |
| `tests/` | Smoke tests |
| `toolchains.json` | Manifest, generated from `published/` and `sdks/` |

## Workflows

| Workflow | Trigger | Action |
|---|---|---|
| Build tool | Manual | Builds one recipe version on 4 platforms, runs its smoke test, optionally publishes a release on channel `stable` and updates the manifest |
| Build SGDK | Manual | Builds `libmd.a` and `libmd_debug.a` from a chosen SGDK repository and ref, optionally publishes on channel `fork` |
| Track upstream | Daily, 05:17 UTC | Records new GBDK-2020, PVSnesLib and SGDK versions on channel `stable` |
| Set channel | Manual | Moves one version between `candidate` and `stable` |
| Check | Push, pull request | Verifies that `toolchains.json` matches its inputs; lints scripts |

Build SGDK reads repository variables `SGDK_FORK_REPOSITORY` and `SGDK_FORK_REF` when its inputs are empty.

Linux builds run in a `manylinux_2_28` container. Minimum glibc: 2.28. macOS builds target macOS 11.0.

## Smoke tests

| Tool | Test |
|---|---|
| `m68k-elf-gcc` | Builds `sample/basics/hello-world` from SGDK 2.11 against its `lib/libmd.a`. Checks ROM size and header. |
| `sgdk-tools` | Assembles a Z80 source with `sjasm`, converts the output with `bintos`, starts `convsym` and `xgmtool`. |

## Local build

Requirements: C and C++ compiler, `make`, `python3`, zlib headers. About 3 GB of free disk for `m68k-elf-gcc`.

```sh
python3 scripts/fetch_sources.py recipes/m68k-elf-gcc/versions.json 13.2.0 "$PWD/build/sources"
bash recipes/m68k-elf-gcc/build.sh 13.2.0 darwin-arm64 "$PWD/build/sources" "$PWD/build/work" "$PWD/build/output"
bash tests/smoke_m68k_elf_gcc.sh build/output/m68k-elf-gcc-13.2.0-darwin-arm64.tar.gz "$PWD/build/smoke"
```

The smoke test needs `java` on `PATH`.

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
| sjasm | zlib-style licence |
| convsym, bintos, xgmtool | MIT |

Source for every binary: the addresses in `recipes/<id>/versions.json`, plus the patches and build script in the same folder at the release tag.
