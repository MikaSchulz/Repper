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
# One set of clips per language. The locale decides which installed voices are
# candidates, and its language part names the files (count-de-12.m4a, counts-de.json);
# the app plays the set that matches the language it is running in, and falls back to
# the synthesiser for a language that has none. English is rendered as en_US: the clips
# are one fixed recording, and en-US is the dialect the app falls back to for English.
#
#   scripts/render_counts.sh de_DE                      # best installed German voice
#   scripts/render_counts.sh de_DE "Anna (Premium)"
#   scripts/render_counts.sh en_US "Ava (Premium)" 80   # up to 80 instead of 50
#
# Premium voices are downloaded under System Settings › Accessibility › Read & Speak ›
# System voice › (i). Nothing here can install them, and `say` only offers what is
# installed, so the pick below is made from that.
#
# Licence. These are recordings of Apple's system voices, which the macOS licence allows
# "to create your own original content and projects for your personal, non-commercial
# use" and nothing else: it names recording, publishing and redistribution "in a
# profit, non-profit, public sharing or commercial context" as excluded. So the clips
# are for builds on your own phone only. The Repper target's Release configuration
# leaves them out of the bundle (EXCLUDED_SOURCE_FILE_NAMES), which is what every
# Archive for TestFlight or the App Store uses, and those builds count with the
# synthesiser instead: the voice then runs on the user's own device, which is what the
# API is for. Clips from a source licensed for redistribution (your own recording, a
# voice actor, a TTS service whose terms allow it) need that exclusion lifted, on
# purpose and not before.

set -euo pipefail

locale="${1:?usage: render_counts.sh <locale, e.g. de_DE or en_US> [voice] [max]}"
lang="${locale%%_*}"
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
out="$repo/ios/Repper/Counts"
max="${3:-50}"

# Premium beats enhanced. Without either, the plain system voice for the locale rather
# than whatever sorts first: for English that would be a novelty voice like "Albert"
# or "Bad News", and for German one of the Eloquence cartoons.
pick_voice() {
    local installed
    installed="$(say -v '?' | grep " $locale " | sed "s/  *$locale .*//" || true)"
    for tier in '(Premium)' '(Enhanced)'; do
        local hit
        hit="$(grep -F "$tier" <<< "$installed" | head -1 || true)"
        [ -n "$hit" ] && { printf '%s' "$hit"; return; }
    done
    case "$locale" in
        de_DE) printf 'Anna' ;;
        en_US) printf 'Samantha' ;;
        en_GB) printf 'Daniel' ;;
        *)     head -1 <<< "$installed" ;;
    esac
}

voice="${2:-$(pick_voice)}"
[ -n "$voice" ] || { echo "No $locale voice installed." >&2; exit 1; }

case "$voice" in
    *'(Premium)'|*'(Enhanced)') ;;
    *) echo "Note: '$voice' is a compact voice — the clips will sound like the phone"
       echo "      already does. Download a premium $locale voice under System Settings >"
       echo "      Accessibility > Read & Speak > System voice > (i), then re-run this"
       echo "      with its name to get the point of the exercise." ;;
esac

mkdir -p "$out"
# Only this language's clips: the other languages' sets live in the same folder.
rm -f "$out"/count-"$lang"-*.m4a "$out/counts-$lang.json"
# Leftovers from before the clips were kept per language.
rm -f "$out"/count-[0-9]*.m4a "$out/counts.json"

# 24 kHz rather than `say`'s 22.05 kHz default: the common rate for neural voices, so
# nothing is resampled away, and plenty for a phone speaker reading out one word.
for n in $(seq 1 "$max"); do
    say -v "$voice" -o "$out/count-$lang-$n.m4a" \
        --file-format=m4af --data-format=aac@24000 "$n"
done

# Recorded next to the clips rather than in a comment here: the app reads it to know how
# far the clips go and which voice is in them, so a re-render needs no code change.
cat > "$out/counts-$lang.json" <<JSON
{
  "voice": "$voice",
  "locale": "$locale",
  "max": $max,
  "licence": "Apple system voice via say: personal, non-commercial use only"
}
JSON

printf 'Rendered %s %s clips with "%s" into %s\n' \
    "$max" "$locale" "$voice" "${out#"$repo"/}"
echo "Debug builds only: Release leaves them out, since Apple's voices are licensed"
echo "for personal use and must not ship in a TestFlight or App Store build."
