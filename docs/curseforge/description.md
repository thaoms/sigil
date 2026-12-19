Sigil tells a Retribution Paladin which seal to press and when. It never presses anything for you.

I built it for my own paladin. Earlier versions were tested solo and in parties; version 0.7.1 has been tested in a simulator, not yet in live WoW. Dungeons and raids are untested.

## What you get

- One halo under your character with the seal to press, the key it is on, your Unsealed Wrath stacks, your swing timer and a mana bar
- It stays quiet most of the time. It only pulses and plays a sound when you need to swap seals
- An Attack macro that Sigil makes for you. Judgement and Holy Strike on one key, so you spam that and only think about seals
- Marks that tell you when to press Hammer of Wrath (target low enough) and Exorcism (undead and demons)
- Seal weaving for Unsealed Wrath. Command and Righteousness by default, but you can pick the pair. 3 and 3 or 3 and 1
- Optional Seal of the Crusader opener, for every target or only elites and bosses
- A mark that tells you when to press Hammer of Justice, just before Judgement
- When mana gets low it stops asking for the expensive stuff and calls Seal of Wisdom
- Reminders when your aura or blessing is missing
- Your look: pick the swap flash (pulsing ring, soft glow or none), its colour, the swap sound and its volume, make the icon fill the circle, and hide the text, the mana bar or the swing timer

## Setup

A setup window opens on your first login. It shows which buttons Sigil uses and what key each one is on, and it can put the missing ones in empty bar slots. It never replaces a button you already have.

`/sigil` opens the options, or use the minimap button.

## Good to know

- WoW Forever hides buffs, mana and damage from addons in combat. When supported, the game draws the stack arcs from your real stacks; otherwise they show Sigil's estimate
- Sigil decides when to swap from its own count of your swings and checks the real buff after each fight when it can. In a group, it can't tell your misses from other players', so it warns that swap calls are estimates
- If you track Unsealed Wrath and Seals in the Cooldown Manager, Sigil warns when its estimate disagrees with the manager
- After a reload in combat, Sigil warns when it doesn't know your active seal. Early seal removal can also go unnoticed while the game hides buffs
- Sigil's own text is in English. It finds spells by their ID, not their name, but other client languages are untested
- Retribution only

## Commands

- `/sigil` options
- `/sigil setup` the setup window
- `/sigil demo` shows every state of the halo out of combat
- `/sigil compare` average kill time per mob for each seal pattern; `/sigil compare reset` clears it

Found a bug? Turn on Debug log in the options, fight a bit, `/reload`, and send me what happened.
