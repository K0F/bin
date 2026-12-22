#!/usr/bin/env bash
# postgen_sync.sh — Sync queued posts from phone-DCIM/postgen to k0f.github.io (dual-node: boxC + GitHub)
set -euo pipefail

PHONE_POSTGEN="${PHONE_POSTGEN:-$HOME/phone-DCIM/postgen}"
REPO="${KOF_REPO:-$HOME/src/k0f.github.io}"
export GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-ssh -o ConnectTimeout=8 -o BatchMode=yes}"
export GIT_TERMINAL_PROMPT=0

if [ ! -d "$PHONE_POSTGEN" ]; then
    mkdir -p "$PHONE_POSTGEN/assets" "$PHONE_POSTGEN/_posts"
fi

if [ ! -d "$REPO" ]; then
    echo "ERROR: k0f.github.io repo not found at $REPO" >&2
    exit 1
fi

BRANCH="$(git -C "$REPO" rev-parse --abbrev-ref HEAD 2>/dev/null || echo master)"
[ "$BRANCH" = "HEAD" ] && BRANCH="master"

# Best-effort pre-sync from available remotes
for r in boxc github origin; do
    git -C "$REPO" remote get-url "$r" >/dev/null 2>&1 || continue
    if git -C "$REPO" fetch --quiet "$r" "$BRANCH" 2>/dev/null; then
        behind="$(git -C "$REPO" rev-list --count "HEAD..FETCH_HEAD" 2>/dev/null || echo 0)"
        if [ "${behind:-0}" -gt 0 ]; then
            git -C "$REPO" pull --rebase --autostash "$r" "$BRANCH" >/dev/null 2>&1 || git -C "$REPO" rebase --abort >/dev/null 2>&1 || true
        fi
    fi
done

COUNT=0
ADDED=()

# Sync assets
if [ -d "$PHONE_POSTGEN/assets" ]; then
    mkdir -p "$REPO/assets"
    for asset in "$PHONE_POSTGEN/assets"/*; do
        [ -e "$asset" ] || continue
        base="$(basename "$asset")"
        if [ ! -f "$REPO/assets/$base" ]; then
            cp -- "$asset" "$REPO/assets/$base"
            ADDED+=("assets/$base")
        fi
    done
fi

# Sync markdown posts
if [ -d "$PHONE_POSTGEN/_posts" ]; then
    mkdir -p "$REPO/_posts"
    for post in "$PHONE_POSTGEN/_posts"/*.markdown; do
        [ -e "$post" ] || continue
        base="$(basename "$post")"
        if [ ! -f "$REPO/_posts/$base" ]; then
            cp -- "$post" "$REPO/_posts/$base"
            ADDED+=("_posts/$base")
            COUNT=$((COUNT + 1))
        fi
    done
fi

if [ "$COUNT" -gt 0 ]; then
    echo "[postgen_sync] Synced $COUNT new post(s) to $REPO"
    git -C "$REPO" add -- "${ADDED[@]}"
    if ! git -C "$REPO" diff --cached --quiet; then
        git -C "$REPO" commit -m "archive: sync $COUNT post(s) via postgen"
    fi

    # Push independently to each unique target (prefer explicit boxc/github remotes)
    TARGETS=()
    for r in boxc github; do
        if git -C "$REPO" remote get-url "$r" >/dev/null 2>&1; then
            TARGETS+=("$r")
        fi
    done
    if [ "${#TARGETS[@]}" -eq 0 ]; then
        while IFS= read -r u; do
            [ -n "$u" ] && TARGETS+=("$u")
        done < <(git -C "$REPO" remote get-url --push --all origin 2>/dev/null || true)
    fi

    OK=0
    FAIL=0
    for t in "${TARGETS[@]}"; do
        if git -C "$REPO" push "$t" "HEAD:$BRANCH"; then
            echo "[postgen_sync] OK -> $t"
            OK=$((OK + 1))
        else
            echo "[postgen_sync] WARN: push failed -> $t" >&2
            FAIL=$((FAIL + 1))
        fi
    done

    if [ "$OK" -eq 0 ]; then
        echo "[postgen_sync] ERROR: push failed for all targets." >&2
        exit 1
    fi
    echo "[postgen_sync] Pushed to $OK/$((OK + FAIL)) target(s)."
else
    echo "[postgen_sync] No new posts to sync."
fi
