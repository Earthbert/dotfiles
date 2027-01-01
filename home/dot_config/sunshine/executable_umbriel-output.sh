#!/bin/sh
set -eu

name=sunshine

case "$1" in
    create)
        umbriel output-destroy "$name" >/dev/null 2>&1 || true

        if [ "${SUNSHINE_CLIENT_HDR:-false}" = true ]; then
            hdr=on
        else
            hdr=off
        fi

        cat > "${XDG_CONFIG_HOME:-$HOME/.config}/umbriel/sunshine-output.toml" <<EOF
[output.$name]
scale = $(LC_ALL=C awk -v w="${SUNSHINE_CLIENT_WIDTH:-1920}" 'BEGIN { printf "%.4f", w / 1920 }')
hdr = "$hdr"
EOF

        umbriel msg config-reload >/dev/null

        umbriel output-create "$name" \
            "${SUNSHINE_CLIENT_WIDTH:-1920}x${SUNSHINE_CLIENT_HEIGHT:-1080}@${SUNSHINE_CLIENT_FPS:-60}" >/dev/null
        ;;
    remove)
        # Give windows that the app's undo command is closing up to 5 seconds to
        # go away, so they do not flash onto a physical monitor.
        i=0
        while [ "$i" -lt 25 ]; do
            left="$(umbriel windows --json |
                jq --arg out "$name:" '[.[] | select(.workspace | startswith($out))] | length')"
            [ "$left" = 0 ] && break
            sleep 0.2
            i=$((i + 1))
        done
        # Move what is left to the focused workspace of another output, so it
        # does not return to the next session's output (see below).
        target="$(umbriel workspaces --json |
            jq -r --arg out "$name" '[.[] | select(.output != $out and .active)]
                | (map(select(.focused)) + .) | first | "\(.name)/\(.output)" // empty')"
        for id in $(umbriel windows --json |
            jq -r --arg out "$name:" '.[] | select(.workspace | startswith($out)) | .id'); do
            [ -n "$target" ] || break
            umbriel msg window-focus "$id"
            umbriel msg window-move-to-workspace-silent "$target"
        done
        umbriel output-destroy "$name" >/dev/null 2>&1 || true
        ;;
esac
