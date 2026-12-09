#!/usr/bin/env bash
# clip-sanitizer.sh — wrapper for zero-bloat C X11 PRIMARY <-> CLIPBOARD sync & sanitizer
export DISPLAY="${DISPLAY:-:0}"
exec /home/kof/bin/clip-sync
