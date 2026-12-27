#!/usr/bin/env bash

set -u

if command -v yt-dlp >/dev/null 2>&1; then
    exec yt-dlp "$@"
fi

printf 'Serpantinum YT Music runtime: yt-dlp is unavailable\n' >&2
exit 127
