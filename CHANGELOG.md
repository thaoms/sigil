# Changelog

## 0.7.1

- Improve combat recommendation reliability (no-issue)
- Preserve existing player-created Attack macros unless explicitly reset
- Warn when seal or stack state is uncertain, and keep group swap estimates labelled
- Retry unavailable buff reads instead of treating them as missing buffs
- Fix talent changes, seal-pair mana estimates, target changes, cooldown checks, demo access and three-stack sound eligibility

Known limits:

- This version has been tested in the simulator, not yet in live WoW.
- Group swap calls are estimates; early seal removal can go unnoticed when combat buffs are hidden.

## 0.7.0

From player feedback on CurseForge:

- Add configurable halo alerts and layout (no-issue)
- Alert sound timing can be limited to the moment three stacks are ready to twist
- Keybind labels, the next-spell preview and all side marks can be hidden independently
- Hammer of Wrath and Exorcism can replace the main circle call instead of appearing beside it
- The ability icon, stack arcs and swing ring can be resized separately, and the whole halo now scales down to 20%
- The small yellow triangle above the halo is removed
- A Cooldown Manager false negative no longer clears the active seal and repeatedly calls Seal of Command

## 0.6.0

From player feedback on CurseForge:

- Spell icons are trimmed: their own border is cut off, so there is no box inside the circle
- "Fill the circle" fills it: the icon now covers the whole inner circle, up to its edge
- The addon is now listed as "Sigil - Paladin Seals", so the name says what it is for. The `/sigil` command and your settings stay as they are
- Nine swap sounds of Sigil's own, made to the same measured level: bell, chime, double chime, glass ping, harp pluck, wood block, soft gong, rising notes and two beeps. The game's sounds are still there, marked "Game:"
- Sound volume: quiet, normal or loud, for Sigil's own sounds. The game's sounds can't be turned up or down by an addon, which is why some of them are hard to hear
- The soft glow is easier to see: a rim of light is drawn over the icon, so the large icon no longer covers it, and the glow behind the halo breathes with it

Known limits:

- Not yet seen in the game: this version was checked with the tests and in a simulator. The simulator plays no sound and does not cut icons round

## 0.5.0

- The options window has four tabs, Halo, Seals, Marks and Advanced, with one column each. It is narrower and shorter than the old two-column window
- Choices are steppers: a back and a next button around the choice, with its place in the list underneath ("2 of 3"). They replace the click-to-cycle buttons and the right-click from 0.4.1
- Stepping through the swap sounds is silent. Play plays the one chosen
- A row that does nothing is greyed out and says why: the flash colour with the flash off, the second seal and the pattern with seal swapping off, the reason line with the text off, the aura with the reminders off
- With the Halo tab open outside a fight, the halo plays the demo, so a change of look shows at once. It stops when you leave the tab, close the window or enter a fight
- The halo size is a row on the Halo tab

Known limits:

- Not yet seen in the game: this version was checked with the tests and in a simulator

## 0.4.1

- Mana no longer counts as low just because one costly spell is out of reach. When the game shows that a spell costing as much as two seal swaps and an attack is affordable, Sigil keeps swapping and keeps the Consecration mark
- The swap flash is gold by default, not the seal's colour (red on Seal of Command). This applies to characters that never ran 0.4.0; one that did keeps the seal colour until you change it. "Seal colour" is still in the options
- In the options, right-click a choice button to go back one step
- `/sigil compare` only compares like with like: a new level, seal pair or opener starts the list again, fights with seal swapping off are left out, and `/sigil compare reset` clears the list. The list says what it was measured with
- With low mana on your main seal, the reason line says so: "Mana is getting low. Staying on your main seal."
- A swap sound that does not play is recorded in the saved log even with the Debug log off
- `/sigil demo` shows the same reason lines as a real fight

Known limits:

- Not yet seen in the game: this version was checked with the tests only

## 0.4.0

From player feedback on CurseForge:

- "When mana runs low" has a new choice, Off: Sigil then never calls Seal of Wisdom and shows no Blessing of Wisdom reminder. Seal of Wisdom also leaves the setup list when it is not used
- Swap flash: choose the pulsing ring (as before), a soft glow on the edge of the circle, or no flash at all
- Flash colour: the seal's own colour (as before), or always gold, white, blue or green
- Icon size: "Fill the circle" draws the spell icon across the whole inner circle
- Show text: turn off the name, reason and reminder lines under the halo. The key number stays on the halo
- The mana bar and the swing timer ring can each be turned off
- Four more swap sounds: whisper chime, map ping, alarm clock and quest complete

## 0.3.1

- The halo stays where you put it when you change its size. It used to shift, more the further it sat from the middle of the screen
- The blessing reminder now works on a game client in any language. It only recognised blessings by their English name
- With no fight and no target, Sigil does a quarter of the work it did; it wakes the moment a fight starts or you pick a target

Known limits:

- Not yet seen in the game: this version was checked with the tests and in a simulator

## 0.3.0

- The halo is quieter. While all there is to press is Attack, the ring fades back and the name and reason lines go; the moment a seal is called it is back at full strength with its pulse and sound. Reminders and the side marks stay as they were. "Fade while attacking" in the options turns this off
- The text under the halo keeps its size when you make the ring smaller, and the ring now goes down to 40%
- `/sigil demo` stops when a fight starts, so it can't cover a real call
- The setup window lists every button again. With two attack keys and the Crusader opener, Seal of Wisdom fell off the end
- If the halo stops updating after an error, Sigil says so once in chat instead of showing an old call
- Your own Hammer of Wrath or Exorcism macro is no longer taken for the Attack key
- An Attack macro you changed yourself is left alone. `/sigil macro reset` puts Sigil's version back
- Turning the Debug log off keeps the error and count mismatch lines
- The seal pattern options no longer name Command and Righteousness, since you can pick the pair
- In the 3 and 3 pattern, the reason line after swapping back says your next swing releases the stacks

Known limits:

- Changing the halo's size also moves it a little; drag it back
- Not yet seen in the game: this version was checked with the tests and in a simulator

## 0.2.4

- The check of Sigil's count against your real stacks after a fight waits until half a second after your last swing. Live, it once ran in the same instant as the killing swing, before the game had added that stack, and reported a drift that wasn't there

## 0.2.3

- The Exorcism mark no longer lights up on every mob where the game hides creature types (seen in Uldaman). It only shows when Sigil can see the target is undead or a demon

## 0.2.2

- Exorcism is out of the Attack macro and gets its own key and a mark on undead and demons, judged by the target's creature type. Below Holy Strike in the macro it never went off: Holy Strike either fires or, on cooldown, stops the press
- Hammer of Wrath seen working live: the mark shows when the target is low enough

## 0.2.1

- A miss on your target up to 2 seconds after you cast Consecration no longer takes a stack back. Consecration's own hits can miss, and live one landed in a swing's window and undid a swing that had landed

## 0.2.0-beta4

- In a group, a miss on your target no longer takes a stack back. In party play those misses were other players', so Sigil was counting one stack too few and calling the swap a swing late
- Hammer of Justice is now always manual, with its mark like Consecration. In the Attack macro it kept Holy Strike from going off while the stun was on cooldown, and lower down it never went off itself. The "Hammer of Justice" automatic option is gone
- Hammer of Wrath is out of the Attack macro too, for the same reason: it only works on a low target and would stop Holy Strike the rest of the fight. It gets its own key and a mark when the game says it can be cast. Sigil trusts that only once it has seen the game refuse it on a healthy target, and ignores the game's answer during the global cooldown, when every spell reads as unusable

Known limits:

- In a group, your own rare miss can leave the count one stack high, so the swap comes a swing early; the arcs always show the real number
- The Hammer of Wrath mark is not tested live yet
- English game client only for now

## 0.2.0-beta3

- The stack arcs are now drawn by the game from your real Unsealed Wrath stacks, in the seal's colour, so they stay right in combat, solo or in a group. No Cooldown Manager setup needed for this
- The Consecration mark only counts enemies near you (Judgement range), and stays on at low mana for pulls of 3 or more
- Your seal and stacks are cleared when you die
- Simpler stack counting with one miss rule everywhere, corrected mid-fight by the Cooldown Manager (if Unsealed Wrath is tracked there) and by Seal of Command extra hits

Known limits:

- The swap call still runs on Sigil's own count, which can be a swing off in a group; the arcs always show the real number
- English game client only for now
- Tested solo; groups, dungeons and raids are not tested yet

## 0.2.0-beta2

First public beta. For Retribution Paladins on WoW Forever 1.60.1.

- One halo showing the seal to press and its key, Unsealed Wrath stacks, the swing timer and a mana bar
- Seal weave for Unsealed Wrath, with a choice of seal pair and two patterns (3 and 3, or 3 and 1)
- Attack macro created and kept up to date for you: Judgement, Hammer of Wrath, Holy Strike, Exorcism on one key
- Optional Seal of the Crusader opener, on every target or only on elites and bosses
- Hammer of Justice manual, automatic when solo, or always automatic
- Low mana handling: drops Consecration and the swap, calls Seal of Wisdom, reminds you to drink
- Reminders for a missing or wrong aura and a missing blessing
- Setup window that finds your keys and can place missing buttons into empty slots
- Minimap button, options window, `/sigil` commands

Known limits:

- English game client only for now
- Tested solo; groups, dungeons and raids are not tested yet
- The game hides buffs, mana and damage from addons in combat, so stacks are counted from your swings and can drift in a group
