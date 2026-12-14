#!/bin/sh
# Fails if the addon assigns a global it shouldn't: a forgotten "local" would
# otherwise leak into the game's shared namespace and only show up in play.
set -e
cd "$(dirname "$0")/.."
ALLOWED='"SLASH_SIGIL1" "SigilCharDB" "SigilDB" "Sigil_OnAddonCompartmentClick"'
bad=0
for f in $(find Sigil -name '*.lua' | sort); do
  # A listing that fails must fail the check, not read as "no globals".
  listing="$(luajit -bl "$f")" || { echo "Could not list $f"; exit 1; }
  for name in $(printf '%s\n' "$listing" | grep -oE 'GSET.*"[^"]+"' | grep -oE '"[^"]+"' | sort -u); do
    case " $ALLOWED " in
      *" $name "*) ;;
      *) echo "$f assigns the global $name"; bad=1 ;;
    esac
  done
done
[ "$bad" -eq 0 ] && echo "No unexpected globals."
exit "$bad"
