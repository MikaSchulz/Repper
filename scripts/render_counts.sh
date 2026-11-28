#!/usr/bin/env bash
#
# Renders the numbers the app announces into audio clips, once, here on a Mac.
#
# The app only ever says a number, so the whole vocabulary is fifty words. Rendering
# them beats speaking them on the phone three times over: a file starts playing
# immediately where a synthesiser has to spin up first, and the announcement already
# lags half a second behind the repetition; it sounds the same on every phone instead
# of depending on whether its owner ever downloaded a voice; and the quality is paid
# for here, once, rather than by the phone in the middle of a set.
#
# The voice is whatever you give it, so a better one is a re-run rather than a rewrite:
#
#   scripts/render_counts.sh                    # best installed German voice
#   scripts/render_counts.sh "Anna (Premium)"   # after downloading one in System Settings
#   scripts/render_counts.sh "Markus (Premium)" 80
#
# Premium voices are downloaded under System Settings › Accessibility › Spoken Content ›
# System Voice › Manage Voices. Nothing here can install them, and `say` only offers what
# is installed, so the pick below is made from that.

set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
out="$repo/ios/Repper/Counts"
max="${2:-50}"

# Eloquence ships a row of cartoon voices (Grandma, Rocko) that `say` labels
# "(German (Germany))", and they are no one's idea of a training partner. Premium beats
# enhanced beats whatever is left, which on an untouched Mac is compact Anna.
pick_voice() {
    local german
    german="$(say -v '?' | grep ' de_DE ' | sed 's/  *de_DE.*//' \
              | grep -v '(German (Germany))' || true)"
    for tier in '(Premium)' '(Enhanced)'; do
        local hit
        hit="$(grep -F "$tier" <<< "$german" | head -1 || true)"
        [ -n "$hit" ] && { printf '%s' "$hit"; return; }
    done
    head -1 <<< "$german"
}

voice="${1:-$(pick_voice)}"
[ -n "$voice" ] || { echo "No German voice installed." >&2; exit 1; }

case "$voice" in
    *'(Premium)'|*'(Enhanced)') ;;
    *) echo "Note: '$voice' is a compact voice — the clips will sound like the phone"
       echo "      already does. Download a premium German voice under System Settings >"
       echo "      Accessibility > Spoken Content > System Voice > Manage Voices, then"
       echo "      re-run this with its name to get the point of the exercise." ;;
esac

rm -rf "$out"
mkdir -p "$out"
for n in $(seq 1 "$max"); do
    say -v "$voice" -o "$out/count-$n.m4a" --file-format=m4af --data-format=aac "$n"
done

# Recorded next to the clips rather than in a comment here: the app reads it to know how
# far the clips go, so re-rendering with a different range needs no code change.
cat > "$out/counts.json" <<JSON
{
  "voice": "$voice",
  "max": $max
}
JSON

printf 'Rendered %s clips with "%s" into %s (%s)\n' \
    "$max" "$voice" "${out#"$repo"/}" "$(du -sh "$out" | cut -f1)"
