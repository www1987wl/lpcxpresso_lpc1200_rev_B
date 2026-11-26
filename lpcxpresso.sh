#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

tools_dir="$PWD/.tools/lpcxpresso"
bin_dir="$tools_dir/vendor/lpcxpresso/bin"
lib_dir="$tools_dir/runtime/usr/lib32"
extra_lib_dir="$tools_dir/runtime/usr/lib/i386-linux-gnu"
mkdir -p "$tools_dir/home" "$tools_dir/vendor"

if [[ ${1:-} == --install && $# == 2 ]]; then
    installer=$(realpath -- "$2")
    mkdir -p "$tools_dir/install-state"
    install_options=(--uid 0 --gid 0 --bind "$tools_dir/install-state" /var/lib)
    command=("$installer" --mode console --prefix "$tools_dir/vendor")
    working_dir="$tools_dir"
elif [[ $# -gt 0 && -x "$bin_dir/crt_emu_cm_redlink" ]]; then
    install_options=()
    command=("$@")
    working_dir="$bin_dir"
else
    printf 'Usage: %s --install PATH or %s TOOL [ARGS...]\n' "$0" "$0" >&2
    exit 2
fi

exec bwrap --die-with-parent --unshare-user --unshare-pid \
    --ro-bind / / --dev-bind /dev /dev --proc /proc --tmpfs /tmp \
    --bind "$tools_dir" "$tools_dir" "${install_options[@]}" --tmpfs /usr/lib \
    --ro-bind /usr/lib/x86_64-linux-gnu /usr/lib/x86_64-linux-gnu \
    --ro-bind "$lib_dir/ld-linux.so.2" /usr/lib/ld-linux.so.2 \
    --setenv LD_LIBRARY_PATH "$bin_dir:$lib_dir:$extra_lib_dir" \
    --setenv HOME "$tools_dir/home" --chdir "$working_dir" -- "${command[@]}"
