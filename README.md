# brun

`brun` ("Bionic run") lets ordinary glibc Linux commands load Android's
Bionic vendor libraries in the same process, without root, inside a PRoot
guest on an AArch64 Android device. It packages the [libhybris](https://github.com/libhybris/libhybris)
bridge with the patches that let Android thread-pointer TLS coexist with
glibc's, plus a launcher and a small loader API. It carries no graphics
shims and no vendor libraries.

```text
glibc command
  -> brun launcher (preloads libhybris-common, sets the Bionic linker environment)
  -> patched libhybris with the embedded Android Q linker
  -> /vendor or /odm library, with its Android dependencies
```

## Requirements

- An AArch64 device running Android 10 or newer. The isolated Bionic TLS
  path is implemented by the Android Q linker.
- A glibc rootfs in PRoot, such as `proot-distro` Ubuntu in Termux.
- Inside the guest: `/system`, `/system_ext`, `/product`, `/vendor`, `/odm`,
  `/apex` and `/linkerconfig/ld.config.txt` from the running Android system.
  Vendor libraries must be readable by the app and must match the running
  Android version.

## Install

Clone this repository inside the guest and run the setup script:

```sh
bash scripts/setup.sh
```

It installs the bridge, the launcher and the probe under `/opt/brun`. On a
non-Debian distro, install the equivalents of `autoconf`, `automake`,
`build-essential`, `git`, `libtool`, `pkg-config` and `python3` first and set
`BRUN_SKIP_APT=1`.

| Variable | Default | Purpose |
| --- | --- | --- |
| `PREFIX` | `/opt/brun` | Installation prefix. |
| `BRUN_SRC_DIR` | `~/.cache/brun` | Source cache and build directory. |
| `BRUN_CONFIGURE_FLAGS` | empty | Extra libhybris `configure` flags, for example `--enable-adreno-quirks`. |
| `BRUN_SKIP_APT` | `0` | Set to `1` to skip package installation. |

## Use

Name the root vendor library with `-p` to load it before `main()`:

```sh
/opt/brun/bin/brun -p /vendor/lib64/egl/libGLES_mali.so \
  /opt/brun/bin/brun-probe /vendor/lib64/egl/libGLES_mali.so
```

A command that loads Android libraries itself through `hybris_dlopen` or
`libbrun` needs no `-p`:

```sh
/opt/brun/bin/brun /opt/brun/bin/brun-probe /vendor/lib64/egl/libGLES_mali.so
```

Without `-p`, Android static TLS is finalized on the first `hybris_dlopen`
instead of before `main()`. That path is less tested than the preload path.

The root library may also be selected with `HYBRIS_TLS_PRELOAD`. In both
cases it must be an absolute `/vendor` or `/odm` path without `..` segments.

## What the launcher sets

- `LD_PRELOAD` for `libhybris-common.so.1`, and `LD_LIBRARY_PATH` with the
  bridge directory in front.
- `HYBRIS_LINKER_DIR`, pointing at the embedded Android linker plugins.
- `HYBRIS_LD_LIBRARY_PATH`: `/system/lib64`, `/system_ext/lib64`,
  `/product/lib64`, `/vendor/lib64` with its `egl` and `hw` subdirectories,
  `/odm/lib64`, the Bionic directories under `/apex`, and every chipset
  subdirectory of `/vendor/lib64` and `/odm/lib64`. `HYBRIS_EXTRA_LIB_DIRS`
  appends more.
- The Android root variables (`ANDROID_ROOT`, `ANDROID_DATA`,
  `ANDROID_RUNTIME_ROOT`, `ANDROID_ART_ROOT`, `ANDROID_I18N_ROOT`,
  `ANDROID_TZDATA_ROOT`) when they are not already set.
- A `PATH` without Termux's own binaries, so no Android executable is picked
  up as a guest tool.

Other `HYBRIS_*` variables pass through unchanged. Run `brun` by its
installed path, or set `BRUN_BRIDGE_DIR` to the directory that holds
`libhybris-common.so.1`.

## Loader API

`libbrun.so.0` wraps `hybris_dlopen`, `hybris_dlsym` and `hybris_dlclose`:

```c
#include <brun.h>

int brun_path_is_allowed(const char *path);
void *brun_open(const char *path);
void *brun_symbol(void *handle, const char *symbol);
int brun_close(void *handle);
const char *brun_error(void);
```

`brun_open` accepts only absolute `/vendor` or `/odm` paths without `..`
segments and loads with `RTLD_NOW | RTLD_LOCAL`. Link with `-lbrun` and
start the program through `brun`.

## Patches

`patches/libhybris/` is applied to the pinned libhybris revision:

1. Locale and UI compatibility fixes.
2. `--enable-relocatable-runtime`, so no absolute library path is recorded in
   the installed binaries.
3. Isolation of Android static TLS in a 64 KiB reserve inside the preloaded
   bridge, with `HYBRIS_TLS_PRELOAD` selecting the root library graph.
4. Redirection of raw `TPIDR_EL0` reads in loaded vendor code to the isolated
   Bionic thread control block.
5. Linker lookup failures reported through `dlerror()` instead of stderr.

## Testing status

The patch set is the one qualified by
[proot-sphal](https://github.com/SaicharanKandukuri/proot-sphal) on
Mali devices. From this repository, the following has been run:

- `make check` and the script syntax checks.
- The launcher's option handling and environment on macOS and in a clean
  Ubuntu 24.04 AArch64 container.
- A complete `scripts/setup.sh` build in that container. The resulting
  bridge passes `packaging/verify_libhybris.py` and exports the same
  libhybris API as the proot-sphal build.

No Android vendor library has been loaded through this repository yet.
That needs a device, and it is the first thing to try.

## Boundaries

- PRoot is not a sandbox, and neither `brun` nor its path checks are a
  security boundary against a vendor library.
- Rootless loading cannot bypass SELinux or inaccessible device nodes.
- Do not redistribute proprietary Android vendor libraries.

## License

Apache-2.0, see [LICENSE](LICENSE). Third-party notices are in
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
