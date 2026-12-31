# Translating Galaxy Map Normandy

Every word Galaxy Map Normandy shows in game, its name included, is a string in its talk files, so you can translate
it with a mod of your own and no change to this one.
[Translating my mods](https://github.com/Maxgoods62/mele-maxgoods-toolkit/blob/main/docs/translating.md) says how to
build it in LE1. This is a mod with talk files: your mod holds copies of its files for your language.

## What a translation mod holds

1. Take this mod's files for your language from `DLC_MOD_GalaxyMapNormandy/CookedPCConsole`, in the mod's download or
   in your game's `BioGame/DLC` folder ([the files](#the-files)). Take both files when your language has two codes.
2. Open each file in Legendary Explorer and replace the text of the ids you translate, in both of its talk tables,
   `GlobalTlk_tlk` and `GlobalTlk_tlk_M`: a male Shepard sees the second (tested), a female Shepard the first (not
   tested).
3. Make a DLC folder of your own ([the DLC folder](https://github.com/Maxgoods62/mele-maxgoods-toolkit/blob/main/docs/translating.md#the-dlc-folder)), whose mount is above this mod's,
   7422, and used by no other mod. Put your files in its `CookedPCConsole`, with exactly the names of the files they
   replace.
4. Install your mod with M3, with the game closed. Galaxy Map Normandy stays installed.

A new version can add ids or change their English text, and since v1.4 its entry in the [CHANGELOG](../CHANGELOG.md)
lists them. Your files replace this mod's files whole, so an id they lack should lose its text (not tested): build
them again from the new version's files. Files made from v1.1 or earlier lack 74220023 and 74220024 (Flight sound
volume), from v1.2 or earlier also 74220025 to 74220027 (the Enter button), from v1.3 or earlier also 74220028 and
74220029 (the percents), from v1.4 or earlier also 74220030 to 74220033 (the Mass relay movie row), and from v1.5.1 or
earlier also 74220034 to 74220037 (the mass relay), 74220058 and 74220059 (the Map autosaves row) and 74220070 to
74220072 (the mission lines).
v2.1, the version with live travel, adds the ids from 74220038 to 74220057 and from 74220080 to 74220090 in the table
below, and changes the text of 74220022.

## The files

A game reads the file of the code it runs
([which code runs](https://github.com/Maxgoods62/mele-maxgoods-toolkit/blob/main/docs/translating.md#the-talk-files)).

| Language | Code | File |
|---|---|---|
| English | none | `DLC_MOD_GalaxyMapNormandy_GlobalTlk.pcc` |
| French | FR, FE | `DLC_MOD_GalaxyMapNormandy_GlobalTlk_FR.pcc`, `DLC_MOD_GalaxyMapNormandy_GlobalTlk_FE.pcc` |
| German | DE, GE | `DLC_MOD_GalaxyMapNormandy_GlobalTlk_DE.pcc`, `DLC_MOD_GalaxyMapNormandy_GlobalTlk_GE.pcc` |
| Italian | IT, IE | `DLC_MOD_GalaxyMapNormandy_GlobalTlk_IT.pcc`, `DLC_MOD_GalaxyMapNormandy_GlobalTlk_IE.pcc` |
| Spanish | ES | `DLC_MOD_GalaxyMapNormandy_GlobalTlk_ES.pcc` |
| Polish | PLPC, PL | `DLC_MOD_GalaxyMapNormandy_GlobalTlk_PLPC.pcc`, `DLC_MOD_GalaxyMapNormandy_GlobalTlk_PL.pcc` |
| Russian | RA, RU | `DLC_MOD_GalaxyMapNormandy_GlobalTlk_RA.pcc`, `DLC_MOD_GalaxyMapNormandy_GlobalTlk_RU.pcc` |
| Japanese | JA | `DLC_MOD_GalaxyMapNormandy_GlobalTlk_JA.pcc` |

## The string ids

[src/tlk/INT.tsv](../src/tlk/INT.tsv) lists every id with its English text, and the other files in `src/tlk/` hold
the same ids in each language.

Each setting has a name, shown on its row and as the title of the pane on the right and of its step page, and a
description, shown in that pane. Mass relay movie, Mission lines and Map autosaves have no step page: their rows show
74220032 (On) or 74220033 (Off). These hold the game's own words for On and Off, string ids 184267 and 184268 in your
language's game files. The descriptions, 74220031, 74220059 and 74220071, name the Off word too: keep them the same. The
game's own words for its Autosave option are string ids 172927 (its name) and 172928 (its description): 74220058 and
74220059 take their word for autosave from these two in each language.

74220038 to 74220051 and 74220080 to 74220090 are the words of live travel. They only show with the mod Better Normandy
Cockpit installed, in a version that has live travel, and so does the Trip pace row of the settings page (74220056 and
74220057). Without it the map has no tabs, so check these words with that mod installed.

| Id | Where it shows | English |
|---|---|---|
| 74220000 | the mod's name: its row in Mod Settings, the title of the pane on the right for that row, the title of the mod's page, the subtitle of each step page | Galaxy Map Normandy |
| 74220001 | a setting's name | Cluster: flight speed |
| 74220002 | its description | How fast the ship flies at cluster level, with the controller and with the mouse. The map cursor, and so what is selected, moves at the same speed. |
| 74220003 | a setting's name | Cluster: turn rate |
| 74220004 | its description | How fast the ship's nose turns toward where it flies at cluster level. |
| 74220005 | a setting's name | Cluster: ship response |
| 74220006 | its description | How closely the ship follows the map cursor at cluster level. Lower values let it glide behind; higher values keep it on the cursor. |
| 74220007 | a setting's name | Cluster: ship size |
| 74220008 | its description | Size of the ship at cluster level. |
| 74220009 | a setting's name | System: flight speed |
| 74220010 | its description | How fast the ship flies in system view, with the controller and with the mouse. The camera follows the ship there, so the view moves faster too. |
| 74220011 | a setting's name | System: turn rate |
| 74220012 | its description | How fast the ship's nose turns toward where it flies in system view. |
| 74220013 | a setting's name | System: ship response |
| 74220014 | its description | How closely the ship follows the map cursor in system view. Lower values let it glide behind; higher values keep it on the cursor. |
| 74220015 | a setting's name | System: ship size |
| 74220016 | its description | Size of the ship in system view. |
| 74220017 | the last row of the settings page, and the title of the pane on the right for that row | Restore defaults |
| 74220018 | its description | Sets every setting on this page back to its default. |
| 74220019 | the subtitle of the settings page | Changes show the next time the map opens. |
| 74220020 | no longer used: leave it out | |
| 74220021 | right of the step in use | Current |
| 74220022 | the description of the mod's row in Mod Settings | Set how the Normandy flies and looks on the map. Adjust flight sound volume, mission lines, and the size and movie of the mass relays. Applies to all saves. |
| 74220023 | a setting's name | Flight sound volume |
| 74220024 | its description | How loud the ship's flight sound is on the galaxy map, at both levels: the whoosh, the engine and the drive. 0% turns it off. |
| 74220025 | the Enter button at cluster level | Enter System |
| 74220026 | the Enter button in system view; in the Live Travel tab, the centre button and the controller's A prompt at the planet the ship is parked at | Enter Orbit |
| 74220027 | the Enter button on something still to scan | Scan |
| 74220028 | a percent: the value of each setting that has steps, and each step | {0}% |
| 74220029 | the 100% step, the default | {0}% (default) |
| 74220030 | a setting's name | Mass relay movie |
| 74220031 | its description | Plays the mass relay movie when you pick another cluster on the galaxy map. Off: the ship jumps there without it. |
| 74220032 | the value of Mass relay movie when it plays, of Mission lines when the lines show, and of Map autosaves when the mod autosaves | On |
| 74220033 | the value of Mass relay movie when it does not, of Mission lines when the lines do not show, and of Map autosaves when the mod does not autosave | Off |
| 74220034 | the mass relay's name: the banner beside the relay in system view; in the cluster's other systems, the box under the relay system's name on the banner of the arrow that points to it; at cluster level, the line under the system's name in the box of the system that holds the relay, and the whole box when that system has no name; the place in 74220046 when a live flight goes to the relay of the ship's own cluster | Mass Relay |
| 74220035 | the Enter button with the cursor on the mass relay in system view; also the text of the controller's A prompt there | Plot Mass Relay Jump |
| 74220036 | a setting's name | Mass relay size |
| 74220037 | its description | Size of the mass relay in system view. |
| 74220038 | the left one of the two tabs at the top centre of the galaxy map: the map as it is without live travel, where a pick takes you there at once | Instant Travel |
| 74220039 | the right tab: pick a place and the ship flies there in real time | Live Travel |
| 74220040 | the centre button on the screen in the Live Travel tab, and the text of the controller's A prompt there | Set Course |
| 74220043 | during a live flight, the button that ends it at once at its destination, and the text of the controller's Y prompt | Arrive Now |
| 74220045 | in the Live Travel tab, the line under the name of the picked place; `{0}` is a time | Flight time {0} |
| 74220046 | the box under the tabs during a live flight; `{0}` is the place's name, `{1}` the time left. After you stop a flight whose place is out of view, `{1}` is the flight time | {0} {1} |
| 74220047 | a time of a minute or more, in 74220045 and 74220046; `{0}` is the minutes, `{1}` two digits of seconds | {0}:{1} |
| 74220048 | a time under a minute, in 74220045 and 74220046; `{0}` is the seconds | {0} s |
| 74220051 | the line under the picked place when no route leads there | No route |
| 74220056 | a setting's name | Trip pace |
| 74220057 | its description | Changes the speed of future planned trips through star systems. Faster-than-light travel and relay jumps keep their duration. |
| 74220058 | a setting's name | Map autosaves |
| 74220059 | its description | Autosaves when the galaxy map opens, when the ship reaches another system and when the map closes. Off: the game makes only its own autosaves. |
| 74220070 | a setting's name | Mission lines |
| 74220071 | its description | Shows the missions and assignments waiting in each cluster and star system under its name on the galaxy map, and on the arrows to the next system. Off: no lines. |
| 74220072 | the last box of a place's mission lines on the galaxy map, when more missions wait there than the boxes show | +{0} more |
| 74220080 | in the Live Travel tab, the left button on the screen, which goes into the picked cluster or system, and the text of the controller's Y prompt | Zoom In |
| 74220081 | in the Live Travel tab, the right button on the screen, which goes one view back. The controller's B prompt is the game's own string 136914 | Zoom Out |
| 74220085 | the line under the picked place when the ship is already there | You are here |
| 74220086 | the line under the place when the story locks the Normandy down while you choose in the Live Travel tab | Travel locked |
| 74220088 | the name with its key on the tab that is not lit, such as Live Travel [F], and on Arrive Now [R]; `{0}` is the name, `{1}` the key, a single letter | {0} [{1}] |
| 74220089 | the centre button's name with its key; `{0}` is the name | {0} [Enter] |
| 74220090 | the line under the picked place when it has not been scanned | Not scanned yet |

In 74220028 and 74220029, `{0}` is the number. Write a percent as the game does in your language: English writes 100%,
French 100 % with a no-break space (U+00A0) before the %. Never use U+202F, the narrow no-break space: the game's fonts
lack it.

In 74220045, `{0}` is a whole time, which the code builds with 74220047 or 74220048, such as 1:25 or 40 s. In
74220046, `{0}` is the name of the place the ship flies to, in the game's own words, and `{1}` is the time left, built
the same way. Keep both placeholders in 74220046, 74220047 and 74220088. In a time the code puts in digits only, and
always two of them for the seconds in 74220047.

The tabs have a fixed width: keep 74220038 and 74220039 to about 16 letters each, since 74220088 can add the key. In
74220088, `{0}` is a word such as 74220038, 74220039 or 74220043, and `{1}` is the letter of its key, such as F. In
74220089, `{0}` is the centre button's word, 74220040 or 74220026, and the name of the Enter key is yours to write:
German has Eingabe, French Entrée. Keep it short. Only the tabs and buttons for keyboard and mouse get the brackets: the
controller's bar shows the word beside the game's own button icon.

In every language but French, 74220080 and 74220081 hold the words of the game's own strings 164809 and 164810. The live
travel words have text in all eight languages, which native speakers have not checked.

In 74220072, `{0}` is how many more missions wait there, which the code writes in digits only, such as 2. Put it where
your language wants it. The box is as wide as the widest of the map's blue boxes; longer words are squeezed sideways,
to no less than three quarters of their width.

As the subtitle of a step page, the mod's name has a line about 459 pixels wide: keep it about as long as "Galaxy Map
Normandy".

The relay's banners grow to fit 74220034, as the game's own name banners do. The Enter button grows up to a quarter
wider for a long label, so 74220025 to 74220027 and 74220035 can be a little longer than the English. Longer text is
narrowed to stay within the button. When a label changes the button's width, the game log has the line
`Enter button: '<label>' is <n> units wide, art widened <x> times`.

The controller's X and B labels are the game's own, in both tabs: Cancel is 168246, Exit is 136915 and Zoom Out is
136914. The system names beside the arrows also come from the game.

The mission lines are the game's own words too: each box is the journal's title for a mission's current step, and a
name banner the mod draws is the game's name for that cluster or system, both read from the game's talk tables in the
language it runs. Only the Mission lines row and the "+{0} more" box are this mod's strings.

Leave out 74220020, which is retired. Every other id up to 74229999 that the table does not list is kept for this mod's
later strings: leave those out of your files too.

## When a string is missing

This section comes from the code and has not been tested. The game log is `Logs\DebugLogger.log` in
`Binaries\Win64`, which a logger ASI such as LE1DebugLogger writes.

If 74220028 or 74220029 has no `{0}`, the pages use the English pattern, and the log has a line with
`Percent pattern`. If 74220034 is empty, the relay's banners show `Mass Relay`, and the log has the line
`Relay look: string 74220034 gave '': English stands in (Mass Relay)`. If 74220035 is empty, the button on the relay
shows `Plot Mass Relay Jump`, and the log has the line `Enter button: string 74220035 gave nothing: English stands in`.
If 74220072 is empty, the last mission box reads the English `+{0} more` with the number in it, and the log has the line
`Missions: string 74220072 gave '': English stands in (+{0} more)`. If it has no `{0}`, the box shows your words with
no number. If a live travel word is empty, or lacks a placeholder the code needs, the map shows the English text, and
the log has a line that starts with `Plan: string`, with its id and `English stands in`.

If 74220025, 74220026 or 74220027 is empty or missing from the file the game reads, the button shows the English word,
and the log has a line with `Enter button: strings`. The Enter button narrows down the cause:

- English words and that log line: the file the game read lacks those ids or leaves them empty, as files made from
  v1.2 or earlier do.
- English words without it: the game runs English or a code not in [the files](#the-files), or your file has English
  words there.
- This mod's words in your language: the game read this mod's file, such as the one for your language's other code,
  or the table of your file that you left unchanged.
- Words that are neither this mod's nor your current ones: a file of the same name at a higher mount, such as another
  translation or an old copy of yours, or another mod with the same ids.

The toolkit page lists the causes under
[When your text does not show](https://github.com/Maxgoods62/mele-maxgoods-toolkit/blob/main/docs/translating.md#when-your-text-does-not-show),
and [Check it in the game](https://github.com/Maxgoods62/mele-maxgoods-toolkit/blob/main/docs/translating.md#check-it-in-the-game)
says how to see the code and the file the game reads.

## What has been tested

On 2026-11-09, in LE1:

- A translation mod built as above, at mount 7480 with a test copy of the English file, replaced the mod's name, a
  setting's name and the percents in an English game. A French game kept this mod's French text, since the
  translation had no French file.
- A test text for the mod's name in this mod's own Russian files showed on its row in Mod Settings, in the pane on the
  right and on the titles of its pages. The French and Japanese files showed their own percents and words.

On 2026-11-10, in a French game, the Mass relay movie row showed its French name, its description and its two
values, and the mod's row in Mod Settings showed its new French description.

On 2026-11-12, in a French game, the mass relay showed this mod's French words: "Relais cosmodésique" on the banner in
system view and in the box at cluster level, and "Saut cosmodésique" on the Enter button. The same day the Mass relay
size row showed its French name, its description and its French percents on the page and on its step page.

On 2026-11-13, in an English game, an arrow's banner showed its system's name in system view.

On 2026-11-25, in English and French games, the controller's bar at galaxy level after the relay read Cancel and Exit
(Annuler and Sortir), and its A prompt on the relay read this mod's 74220035 (Plot Mass Relay Jump, Saut cosmodésique).
The bar was switched on by script; a check by hand with a real Xbox controller followed. Read from the game's files,
168246 is the word for Cancel in both talk tables of all eight languages.

On 2026-11-28, in LE1, with a male Shepard and M3 starting the game:

- Without a translation mod, a Russian game showed this mod's Russian words on the Enter button, at both levels.
- A test mod at mount 7481 held copies of this mod's `_RA` and `_RU` files, with a different marker in each file and
  table in place of the mod's name, a setting's name and the three Enter button words. With English VO off a Russian
  game ran `RA` and showed the `_RA` markers, with it on `RU` and the `_RU` ones, from `GlobalTlk_tlk_M` in both, on
  the Enter button at both levels and on the mod's row in Mod Settings. In the `RA` game, the settings page also
  showed the Mass relay movie row's Russian name and Off value from the copy.
- An English game with the same test mod showed this mod's English words.

On 2026-12-08 and 2026-12-09, in English games, the mission lines showed the game's own journal titles, such as
Noveria: Peak 15, and a name banner of the mod's own showed the game's name for Strenuus.

On 2026-12-09, in LE1:

- An English game showed the Mission lines row with its description and its On value, and the "+{0} more" box as +2
  more, at cluster and galaxy level.
- In Russian and Japanese games, the mission lines showed the game's journal titles in Cyrillic and Japanese, and the
  arrows' banners the game's system names. The relay's 74220034 showed this mod's words (Ретранслятор, マス リレイ).
  The settings page showed the Mass relay movie and Mass relay size rows' names in the language, and 74220032 as Вкл.
  and オン. In the Japanese game the Mission lines row, its description and the +2 more box showed the English that
  this mod's Japanese file holds.
- A test text in this mod's own Russian files for 74220070 and 74220072 showed on the Mission lines row, as the title of
  the pane on the right, and in the box with the count put in (`TESTRU72 +2`). The description, 74220071, showed the
  English that the Russian file holds.
- In a French game, the controller's A prompt read Saut cosmodésique right after the map opened again on the relay.
- In Russian and Japanese games, the map's own lines Arcturus Station and Pinnacle Station read in English. They are
  not this mod's strings.

On 2026-12-30, in an English game, the tabs, the buttons, the flight time, the box during a flight and You are here
showed this mod's words. On 2026-12-31, in an English game, the settings page of v2.0 showed the Map autosaves row with
its description and its On and Off values.

Still untested: the live travel words (74220038 to 74220051 and 74220080 to 74220090) in languages other than English,
No route, Travel locked and Not scanned yet in any language, the Trip pace row (74220056 and 74220057) and the Map
autosaves row (74220058 and 74220059) in languages other than English, the mission lines in French, German, Italian,
Spanish and Polish, the Mass relay movie row in German, Italian, Spanish and Polish, its description in Russian and
Japanese, the Mass relay size row in German, Italian, Spanish and Polish, its description and step page in Russian and
Japanese, the relay's words in German, Italian, Spanish and Polish, the Enter button's 74220035 on the relay in Russian
and Japanese, the arrows' banners in French, German, Italian, Spanish and Polish, the controller's B and X labels and
its A prompt on the relay in languages other than English and French, the Scan word with a translation, the cases under
[When a string is missing](#when-a-string-is-missing), and what the toolkit page lists as untested.
