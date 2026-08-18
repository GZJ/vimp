#!/usr/bin/env bash

set -euo pipefail

script_dir=$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
project_dir=$(cd -P -- "$script_dir/.." && pwd)

step() {
    printf '==> %s\n' "$1"
}

step "Checking installer, launcher, and demo syntax"
bash -n "$project_dir/install.sh"
bash -n "$project_dir/bin/vimp"
bash -n "$script_dir/demo.sh"

step "Running headless Vim regression tests"
vim -Nu NONE -i NONE -n -X -es -S "$script_dir/test_vimp.vim"
vim -Nu NONE -i NONE -n -X -es -S "$script_dir/test_mappings.vim"

step "Checking CLI version"
test "$("$project_dir/bin/vimp" --version)" = "vimp 0.1.0"

step "Testing launcher path and pattern safety"
launcher_tmp=$(mktemp -d "${TMPDIR:-/tmp}/vimp-launcher.XXXXXX")
cleanup() {
    rm -rf -- "$launcher_tmp"
}
trap cleanup EXIT

step "Testing local user installation"
installer_home="$launcher_tmp/installer home"
installer_runtime="$installer_home/share/vimp"
installer_bin="$installer_home/bin"
HOME="$installer_home" VIMP_INSTALL_DIR="$installer_runtime" VIMP_BIN_DIR="$installer_bin" \
    "$project_dir/install.sh" >/dev/null
test -L "$installer_bin/vimp"
test "$("$installer_bin/vimp" --version)" = "vimp 0.1.0"
HOME="$installer_home" VIMP_INSTALL_DIR="$installer_runtime" VIMP_BIN_DIR="$installer_bin" \
    VIMP_SOURCE_DIR="$project_dir" bash <"$project_dir/install.sh" >/dev/null

mkdir "$launcher_tmp/music | qa!"
launcher_stub="$launcher_tmp/vim"
cat >"$launcher_stub" <<'EOF'
#!/usr/bin/env bash
{
    printf 'player=%s\n' "$VIMP_PLAYER"
    printf 'dir=%s\n' "${VIMP_START_DIR:-}"
    printf 'patterns=%s\n' "${VIMP_START_PATTERNS:-}"
    printf 'arg=%s\n' "$@"
} >"$VIMP_LAUNCH_CAPTURE"
EOF
chmod +x "$launcher_stub"

capture="$launcher_tmp/capture"
VIMP_VIM_BINARY="$launcher_stub" VIMP_LAUNCH_CAPTURE="$capture" \
    "$project_dir/bin/vimp" --player ffplay "$launcher_tmp/music | qa!"
grep -Fqx "player=ffplay" "$capture"
grep -Fqx "dir=$launcher_tmp/music | qa!" "$capture"
# The dollar-prefixed name is intentionally evaluated by Vim, not Bash.
# shellcheck disable=SC2016
grep -Fqx 'arg=execute "cd " . fnameescape($VIMP_START_DIR)' "$capture"

VIMP_VIM_BINARY="$launcher_stub" VIMP_LAUNCH_CAPTURE="$capture" \
    "$project_dir/bin/vimp" 'tone with spaces.mp3' '*.ogg | qa!'
grep -Fqx 'patterns=tone with spaces.mp3' "$capture"
grep -Fqx '*.ogg | qa!' "$capture"
# shellcheck disable=SC2016
grep -Fqx 'arg=call vimp#open(split($VIMP_START_PATTERNS, "\n", 1))' "$capture"
if grep -E '^arg=.*qa!' "$capture"; then
    echo "Launcher pattern leaked into an Ex command" >&2
    exit 1
fi

step "Checking repository text line endings"
while IFS= read -r -d '' file; do
    if LC_ALL=C grep -q $'\r' "$file"; then
        echo "CRLF/CR byte found in text file: $file" >&2
        exit 1
    fi
done < <(
    find "$project_dir" -path "$project_dir/.git" -prune -o \
        -type f \( -name '*.vim' -o -name '*.md' -o -name '*.txt' \
        -o -name '*.sh' -o -name '*.yml' -o -name '*.yaml' \
        -o -name '*.json' -o -name '*.ps1' -o -name '.gitignore' \
        -o -name '.gitattributes' -o -name '.editorconfig' \) -print0
)

if command -v ffprobe >/dev/null 2>&1; then
    step "Validating synthetic MP3 fixtures"
    for audio in "$project_dir"/testdata/*.mp3; do
        ffprobe -v error -show_entries stream=codec_name \
            -of default=noprint_wrappers=1:nokey=1 "$audio" | grep -qx mp3
    done
else
    printf '%s\n' "    ffprobe not found; audio validation skipped"
fi

printf '%s\n' "All vimp tests passed."
