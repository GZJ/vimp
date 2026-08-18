#!/usr/bin/env bash
# Open an interactive vimp demo with the bundled synthetic audio fixtures.

set -euo pipefail

script_dir=$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
project_dir=$(cd -P -- "$script_dir/.." && pwd)

usage() {
    cat <<'EOF'
Usage: ./test/demo.sh [--player NAME]

Open vimp interactively with the synthetic MP3 files under testdata/.
NAME may be auto, mpv, vlc, or ffplay (default: auto).

Keys inside the demo:
  Enter  play the selected tone       Space  pause/resume
  J/K    play next/previous tone      s      stop
  ?      show all shortcuts           q      stop and quit
EOF
}

player=auto
while (($#)); do
    case $1 in
        -p|--player)
            if (($# < 2)); then
                printf '%s\n' "demo: --player requires a value" >&2
                exit 2
            fi
            player=$2
            shift 2
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            printf 'demo: unknown option: %s\n' "$1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

available=()
command -v mpv >/dev/null 2>&1 && available+=(mpv)
if command -v cvlc >/dev/null 2>&1 || command -v vlc >/dev/null 2>&1; then
    available+=(vlc)
fi
command -v ffplay >/dev/null 2>&1 && available+=(ffplay)

printf '%s\n' 'vimp interactive demo'
printf 'Audio:  %s\n' "$project_dir/testdata"
printf 'Player: %s\n' "$player"
if ((${#available[@]})); then
    printf 'Found:  %s\n' "${available[*]}"
else
    printf '%s\n' 'Found:  no built-in player (browsing works, playback will not)'
fi
printf '%s\n' 'Keys: Enter=play  Space=pause/resume  J/K=next/previous  s=stop  ?=help  q=quit'
printf '%s\n' 'Opening Vim...'

exec "$project_dir/bin/vimp" --player "$player" "$project_dir/testdata"
