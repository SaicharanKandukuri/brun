#!/usr/bin/env bash
set -euo pipefail

repo_root=$(CDPATH='' cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
prefix=${PREFIX:-/opt/brun}
src_root=${BRUN_SRC_DIR:-$HOME/.cache/brun}
work=$src_root/work
jobs=$(nproc)

[[ $(uname -m) == aarch64 ]] || { printf 'setup: AArch64 guest required\n' >&2; exit 2; }
[[ $src_root == /* && $src_root != / ]] || {
    printf 'setup: BRUN_SRC_DIR must be an absolute path other than /\n' >&2
    exit 2
}

export DEBIAN_FRONTEND=noninteractive
if [[ ${BRUN_SKIP_APT:-0} != 1 ]]; then
    apt-get update
    apt-get install -y --no-install-recommends \
        autoconf automake build-essential ca-certificates git libtool pkg-config python3
fi

rm -rf "$work"
"$repo_root/scripts/fetch-sources.sh" "$work"

android_libs=/system/lib64:/system_ext/lib64:/product/lib64
android_libs+=:/vendor/lib64:/vendor/lib64/egl:/vendor/lib64/hw
android_libs+=:/odm/lib64:/apex/com.android.runtime/lib64/bionic
common_flags="-O2 -g0 -Wa,--noexecstack -fPIC -ffile-prefix-map=$work=."

cd "$work/libhybris/hybris"
./autogen.sh
./configure --prefix="$prefix" --libdir="$prefix/lib" \
    --with-android-headers="$work/android-headers-30" \
    --with-default-hybris-ld-library-path="$android_libs" \
    --enable-arch=arm64 --enable-mali-quirks --enable-property-cache \
    --enable-relocatable-runtime --disable-debug \
    ${BRUN_CONFIGURE_FLAGS:-} \
    CFLAGS="$common_flags" CXXFLAGS="$common_flags" LDFLAGS="-Wl,-z,noexecstack"
make -C common -j"$jobs"
make -C common install

make -C "$repo_root" HYBRIS_PREFIX="$prefix" PREFIX="$prefix" all install
install -Dm755 "$repo_root/scripts/brun" "$prefix/bin/brun"
install -d "$prefix/share/licenses/brun/libhybris"
install -m 0644 "$work"/libhybris/LICENSE.* "$prefix/share/licenses/brun/libhybris/"

python3 "$repo_root/packaging/verify_libhybris.py" "$prefix/lib/libhybris-common.so.1"

for required in bin/brun bin/brun-probe lib/libbrun.so.0 \
    lib/libhybris-common.so.1 lib/libhybris/linker/q.so; do
    [[ -e $prefix/$required ]] || {
        printf 'setup: missing output: %s\n' "$required" >&2
        exit 3
    }
done

printf '\nBuild finished. With /system, /vendor, /odm, /apex and /linkerconfig visible\n' \
    'in the guest, load a vendor library:\n' \
    '  %s/bin/brun -p /vendor/lib64/egl/libGLES_mali.so \\\n' \
    '    %s/bin/brun-probe /vendor/lib64/egl/libGLES_mali.so\n\n' \
    'For commands that call hybris_dlopen themselves, omit -p:\n' \
    '  %s/bin/brun COMMAND [ARG...]\n' \
    "$prefix" "$prefix" "$prefix"
