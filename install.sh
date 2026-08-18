#!/usr/bin/env bash
# Install the complete vimp runtime and expose its launcher on PATH.

set -euo pipefail

usage() {
    cat <<'EOF'
Usage: install.sh [--install-dir DIR] [--bin-dir DIR] [--ref REF]

Options:
  --install-dir DIR  Runtime destination (default: $XDG_DATA_HOME/vimp)
  --bin-dir DIR      Launcher destination (default: $HOME/.local/bin)
  --ref REF          GitHub branch or tag to download (default: main)
  -h, --help         Show this help

Environment variables with the same names are also supported:
VIMP_INSTALL_DIR, VIMP_BIN_DIR, VIMP_REF, and VIMP_SOURCE_DIR.
EOF
}

if [[ -z ${HOME:-} ]]; then
    printf '%s\n' 'vimp installer: HOME is not set' >&2
    exit 2
fi

data_home=${XDG_DATA_HOME:-$HOME/.local/share}
install_dir=${VIMP_INSTALL_DIR:-$data_home/vimp}
bin_dir=${VIMP_BIN_DIR:-$HOME/.local/bin}
ref=${VIMP_REF:-main}

while (($#)); do
    case $1 in
        --install-dir|--bin-dir|--ref)
            if (($# < 2)); then
                printf 'vimp installer: %s requires a value\n' "$1" >&2
                exit 2
            fi
            case $1 in
                --install-dir) install_dir=$2 ;;
                --bin-dir) bin_dir=$2 ;;
                --ref) ref=$2 ;;
            esac
            shift 2
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            printf 'vimp installer: unknown option: %s\n' "$1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

case $install_dir in
    /*) ;;
    *)
        printf '%s\n' 'vimp installer: --install-dir must be an absolute path' >&2
        exit 2
        ;;
esac
case $bin_dir in
    /*) ;;
    *)
        printf '%s\n' 'vimp installer: --bin-dir must be an absolute path' >&2
        exit 2
        ;;
esac
if [[ -z $ref || $ref == *..* || $ref == /* ]]; then
    printf '%s\n' 'vimp installer: invalid --ref value' >&2
    exit 2
fi

launcher=$bin_dir/vimp
if [[ -e $launcher && ! -L $launcher ]]; then
    printf 'vimp installer: refusing to replace existing file: %s\n' "$launcher" >&2
    exit 1
fi
if [[ -L $launcher && $(readlink "$launcher") != "$install_dir/bin/vimp" ]]; then
    printf 'vimp installer: refusing to replace existing link: %s\n' "$launcher" >&2
    exit 1
fi

installer_source=${BASH_SOURCE[0]-}
installer_dir=''
if [[ -n $installer_source ]] && \
        resolved_installer_dir=$(cd -P -- "$(dirname -- "$installer_source")" 2>/dev/null && pwd); then
    installer_dir=$resolved_installer_dir
fi
source_dir=${VIMP_SOURCE_DIR:-}
if [[ -n $source_dir ]]; then
    if ! source_dir=$(cd -P -- "$source_dir" 2>/dev/null && pwd); then
        printf 'vimp installer: invalid VIMP_SOURCE_DIR: %s\n' "$source_dir" >&2
        exit 2
    fi
elif [[ -n $installer_dir && -f $installer_dir/plugin/vimp.vim && -x $installer_dir/bin/vimp ]]; then
    source_dir=$installer_dir
fi

temp_dir=$(mktemp -d "${TMPDIR:-/tmp}/vimp-install.XXXXXX")
cleanup() {
    rm -rf -- "$temp_dir"
}
trap cleanup EXIT

staging=$temp_dir/runtime
mkdir -p -- "$staging"
if [[ -n $source_dir ]]; then
    tar -C "$source_dir" --exclude=.git -cf - . | tar -C "$staging" -xf -
else
    archive=$temp_dir/vimp.tar.gz
    url=https://github.com/GZJ/vimp/archive/refs/heads/$ref.tar.gz
    if [[ $ref == v* ]]; then
        url=https://github.com/GZJ/vimp/archive/refs/tags/$ref.tar.gz
    fi
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL "$url" -o "$archive"
    elif command -v wget >/dev/null 2>&1; then
        wget -qO "$archive" "$url"
    else
        printf '%s\n' 'vimp installer: curl or wget is required' >&2
        exit 127
    fi
    tar -xzf "$archive" -C "$staging" --strip-components=1
fi

if [[ ! -x $staging/bin/vimp || ! -f $staging/plugin/vimp.vim ]]; then
    printf '%s\n' 'vimp installer: downloaded runtime is incomplete' >&2
    exit 1
fi

mkdir -p -- "$(dirname -- "$install_dir")" "$bin_dir"
backup=$temp_dir/previous
if [[ -e $install_dir || -L $install_dir ]]; then
    mv -- "$install_dir" "$backup"
fi

if ! mv -- "$staging" "$install_dir"; then
    if [[ -e $backup || -L $backup ]]; then
        mv -- "$backup" "$install_dir"
    fi
    printf '%s\n' 'vimp installer: unable to install runtime' >&2
    exit 1
fi

if [[ ! -L $launcher ]] && ! ln -s -- "$install_dir/bin/vimp" "$launcher"; then
    mv -- "$install_dir" "$temp_dir/failed"
    if [[ -e $backup || -L $backup ]]; then
        mv -- "$backup" "$install_dir"
    fi
    printf '%s\n' 'vimp installer: unable to create launcher link' >&2
    exit 1
fi

printf 'Installed vimp runtime: %s\n' "$install_dir"
printf 'Installed vimp command: %s\n' "$launcher"
case :$PATH: in
    *:"$bin_dir":*) ;;
    *) printf 'Add %s to PATH before running vimp.\n' "$bin_dir" ;;
esac
