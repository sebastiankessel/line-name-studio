# Testing Line Name Studio in the game

Version 1.0, revision 1. Nobody has run this build in the game yet. It was written and tested
offline only (42 specs with stand-ins for the engine and the GUI). Use a copy of a save.

New mod code loads only when the game starts. After each new staging, quit TF3 fully (Cmd+Q) and
start it again. Loading a save again is not enough.

## Setup

1. `tools/deploy.sh` stages the mod in `staging_area/`.
2. Load a save with a mix of lines (the Argentina save is good), save it under a new name, for
   example `lns-test`, and use only that copy.
3. Turn **Line Roles off** for this save. Two mods that rename lines fight each other.
4. Turn on **Line Name Studio**.

## P. Probe (done 2026-12-21, probe deleted; results in .planning/01-probe-results.md)

Press **LNS probe** in the mod buttons at the top of the screen.

- [x] P1. Button looks: which of A to E show their color (teal), and how do they look on hover?
      (The role chips use C: a colored Component inside a flat button.)
- [x] P2. The window opens in the middle of the screen.
- [x] P3. The color picker (4) opens the game's palette; the picked color shows.
- [ ] P4. Save data +1, then save the game, quit, start again, load: does the number keep counting?
- [x] P5. Userdata write+read: does the text under it say it read back what it wrote?
- [x] P6. Press 7 and 8, then copy the `[lns_probe]` lines from `stdout.txt`. They hold the game
      language, the line stops, their load fields, towns and cargo names.
- [x] P7. Open a line: three small colored buttons show under the line name. Do they keep their
      colors, and is the dimmed one see-through?

## A. Start

- [ ] A1. The save loads with both mods. If the game refuses it, copy the error text.
- [ ] A2. **Line names** shows in the mod buttons. Nothing is renamed or recolored yet.
- [ ] A3. Press it: the studio opens in the middle with four tabs: Line names, Vehicle names,
      Roles and names, Colors.

## B. Line names

- [ ] B1. The rail on the left lists Passenger and Freight, then the nine roles.
- [ ] B2. The pattern shows as blocks in a strip. Click a block: it gets a ring, its help and its
      options show. ◀ ▶ move it; ✕ removes it (✕ is gray for Number, which every name needs).
- [ ] B3. "+ Block" items add a block after the selected one; hover shows their help.
- [ ] B4. The preview on the right shows your own lines with their new names, and
      "Longest name: n of 60 characters". The − and + change the limit.
- [ ] B5. A freight line with two stops in other towns, e.g. Neuquén to the Río Negro refinery,
      reads like `XF-R-004 | Neuquén – Río Negro | Oil, Fuel`.

## C. Vehicle names

- [ ] C1. Off by default. Turn on Name vehicles too: the preview shows `XF-TM-002/1` style names.

## D. Roles and names

- [ ] D1. Roles: the codes match the game language (English LC SH RG IC EX WK FR XF DL; Spanish
      LO TS RG IU EX TR CA TF DI). A code edit shows in the preview.
- [ ] D2. Towns: the search finds a town; a short name or code typed there shows in the preview.
- [ ] D3. Words: Station → Sta. is listed; + Add a word adds a row.
- [ ] D4. Cargo: a short name for Oil shows in a freight preview with short names on.
- [ ] D6. Towns, Words and Cargo show two columns, filled from the top, without a scroll bar. The page
      buttons only show when there is more than one page.
- [ ] D7. The search works in all five lists, finds codes and short names too, and is empty again after a
      switch to another list.
- [ ] D5. Click through Roles, Types, Towns, Words and Cargo: the buttons and the top of each list stay
      in the same place, the window keeps its size, and no list needs its scroll bar.

- [x] D8. Roles: **How the mod picks a role** turns blue and the last column says when a line gets each
      role, the longest on two lines. No text is cut off, in English and in Spanish, and the list keeps its height. Another click
      brings the help back.
- [x] D9. Types: a line under the list says how the mod finds a line's type.
- [x] D10. Direction: a loop with the Local role shows CW or CCW and the arrow. Give it the Regional role: the
      arrow is gone at once and the new name has no direction. Back to Local: both are back.
- [x] D11. A new truck line from a warehouse to a stop that reaches town buildings is Distribution; to a
      warehouse, or to a stop that reaches nothing, it is Transfer.
- [x] D12. A new bus line between two towns less than 4 km apart is Regional; one across the map is
      Intercity. The same goes for a train, a ship and a plane.

D8 to D12: ticked on 2026-12-24 because Seb said to take them as passed.

## E. Colors

- [ ] E1. Line colors By role, By vehicle type, By cargo and Game colors switch the pickers shown.
- [ ] E2. Vehicle colors Follow the line, By cargo, Game colors.
- [ ] E3. With Follow the line, press Rename and recolor all lines now (Tools tab): the trams of
      DL-TM-009 turn purple like their line, every car that can be painted.
- [ ] E4. Buy a vehicle for a colored line: within a few seconds it has the line's color.
- [ ] E5. Change a line's color in the game: its vehicles follow. With Color locked they don't.

## F. Save

- [ ] F1. The footer says "Save and rename N lines". Press it: the button counts "Renaming x of N",
      the game does not stall, the window can stay open.
- [ ] F2. Lines whose old name began with a role code (e.g. `XF-TM-002 | Santa Cruz`) keep that role
      and their color.
- [ ] F3. Line colors change as chosen on the Colors tab.
- [ ] F4. Save the game, quit (Cmd+Q), start, load: the studio shows the same settings.

## F2. Drafts (revision 3; tested by Seb 2026-12-22, all passed)

- [x] F5. Change something, close the window with right-click or Esc, open it again: the change is there.
- [x] F6. Type in a Roles and names field and right-click while the cursor is still in it: the text is
      kept. The same with Esc. Try it a few times on Roles, Types, Towns and Cargo.
- [x] F7. **Save without renaming**: no line changes, also after a minute.
- [x] F8. **Discard changes** asks for a second click, then the window shows the old settings.
- [x] F9. Save the game after Save without renaming, quit, start, load: the change is still there.
- [x] F10. The footer ends in line with the preview panel, with and without Discard changes.
- [x] F11. Direction block: Text before shows only on loop lines.
- [x] F12. Towns and Cargo fields hold the name itself. Click, press End, edit: the name stays.
- [x] F13. Roles and names, Types: change T to Truck; the preview of a truck line shows it.
- [x] F14. Remove Number: the preview has no number, and an amber line warns about equal names.

## G. Line window

- [ ] G1. Open a line: under its name, a row with a person icon and six role chips, and a row with a
      cargo icon and three.
      Chips that don't fit the line are dimmed; the line's role has a ring.
- [ ] G2. Click another role: the line is renamed (and recolored if Color auto).
- [ ] G3. Rename the line by hand in the game: the mod leaves it, and Name locked shows.
- [ ] G5. The same with the line window closed again: within some seconds the line has its lock (Tools,
      Locks counts it), and Save and rename all lines leaves its name.
- [ ] G6. Tools, Locks, Unlock all lines: the counts go to 0 and stay there. Names only change with the
      next Save and rename.
- [ ] G4. Name auto gives the line back to the mod; Color locked keeps a color you set.

## I. Line Manager: arrows and long names (not run in the game yet)

Use a line whose name holds the Direction block, and one with a name too long for its row.

- [ ] I1. A loop named `LC-B-001 CW | ...` shows a clockwise arrow in place of CW. The line window and
      the map still show CW. A line that goes out and back has no arrow.
- [ ] I12. The text before the direction stays: `LC-B-004 | Salta | CW` shows ` | ` and then the arrow. A
      name without the pattern's text before (`Misiones CW` while the pattern writes ` | CW`) keeps its
      text until Save and rename all lines.
- [ ] I14. With Text before empty the name reads `Tucumán CW` (the mod adds the space), and the arrow shows after it.
- [ ] I13. A name with an arrow has as much room as the names around it, and its last letter and its arrow are whole. An arrow at
      the end of a name shows also when the name is too long.
- [ ] I2. A name without an arrow looks exactly as before: same place, same cut.
- [ ] I3. The mouse on a cut name: the full name shows as a tooltip, and the name glides to its end,
      waits and starts over. It stops when the mouse leaves. A name that fits does not move.
- [ ] I4. The row does not jump when the mouse comes to a name, also the very first time. No scroll
      bar shows under the name.
- [ ] I5. Click, double-click, rename (pencil) and the color button still work on such rows. The mouse
      wheel over a name scrolls the list.
- [ ] I6. While one line is being renamed, the other lines and the depots keep their right names.
- [ ] I7. Options (without K247 Control Panel), Line Manager: each switch turns its part off after Save and rename all lines.
- [ ] I8. The same with small, medium and large text, and in Spanish (H, AH).
- [ ] I9. Line Insights on: its columns stay in line, and names with an arrow don't push them.
- [ ] I10. Visual Auto Namer on, with and without Line Insights: its own names stay as it draws
      them; the other lines have ours.
- [ ] I11. The Argentina save (196 lines): the Line Manager opens and scrolls as fast as before.

2026-12-27: Seb tested the build of 2.2.1 with the arrow name below ("works perfect"), without going through the boxes one by one.

A name follows the room of its row (the row must be full: use an arrow name of about 110 letters, since SJ Line
Manager UI widens the window for shorter ones; leave without saving afterwards):

- [ ] I21. The glide reaches the last letter ("Aires" before an arrow at the end), with the columns on and off.
- [ ] I15. Mouse off the rows, switch all Line Insights columns on, then off. Within about two seconds the name is
      shorter, then as long as before. The other columns stay in line.
- [ ] I16. The same with the mouse on the name while the columns change (K247 Control Panel open beside it, or change
      them and point at the name at once): the glide reaches the last letter with the columns on and with them off.
- [ ] I17. An arrow name that just fits with the columns off is cut, not squeezed, with them on, and whole again after.
- [ ] I18. The same with the arrow at the very end of the name: it always shows.
- [ ] I19. No flicker and no plain `CW` while a name changes its room. No faint second text under it. Short arrow names and
      names without an arrow stay as they were, and the columns are not pushed to the right.
- [ ] I20. `stdout.txt` has no `could not` lines of this mod.

## K. Lines that go out and back

- [x] K1. A line with the stops A, B, C, D, C, B is named A – D: in the Argentina save, unlock IC-R-002 and
      it stays "Buenos Aires – Catamarca" (it was "Buenos Aires – Mendoza").
- [x] K2. After Save and rename all lines, RG-TM-002 (Argentina save) ends at the stop where it turns back.
      A shuttle still ends at its hub, also when the hub is on the way: SH-TM-013 stays "Santa Cruz – Station".
- [x] K4. A new tram line from La Rioja to Catamarca's train station gets SH, not RG. A line between two towns
      with no hub at its ends still gets RG.
- [ ] K5. With Line colors on Game colors, the line window shows "Line colors: Game colors" in place of Color
      auto. With By role, a click on SH turns the line teal.
- [ ] K3. A loop keeps its last stop and its CW or CCW. A line that goes out and back has no direction.

## L. Passengers or freight (v1.2.0)

- [x] L1. A truck line that ends in a second town gets DL. In its cargo window switch every cargo off and
      passengers on: it stays DL.
- [x] L2. Send all its trucks to the depot and sell them: it stays DL.
- [x] L3. Build a bus line between two towns without vehicles, then buy a bus: it is RG (or SH at a station).
- [x] L4. Load the save: no line that was right before changes its role.

## N. The type of a line (v1.2.0)

- [x] N1. The Argentina save: a moment after loading, DL-TM-030 (Corrientes – Chaco, a truck) turns into DL-T.
      RG-TM-002 (buses) turns into RG-B. A line with real trams, such as DL-TM-025, stays TM.
- [ ] N2. Build a truck line on streets with tram tracks and buy a truck: T. Sell it: still T.

## M. Buttons that look like buttons (v1.2.0; Seb confirmed them in English)

- [x] M1. Line window: Name auto and Color auto are filled gray buttons with an edge and an open lock. A click
      turns them blue with a closed amber lock. The mouse on one makes it lighter.
- [x] M2. The role buttons are rounded and colored, and the chosen one has a white edge and a check mark. The
      roles that don't fit the line are dimmed, can be read, and still work.
- [ ] M3. Nothing is cut off in the line window, with small, medium and large text, and in Spanish.
      Seen in English. Spanish is only measured offline: the longest lock row takes about 374 of 440 units.
- [x] M4. The studio, every tab: the buttons have the same look, the chosen one is blue, a disabled one is dark
      with gray text. The blocks wrap inside their box and the footer fits.

## H. Automatic

- [ ] H1. Build a new line: with its second stop it gets a role and a name a few seconds later.
- [ ] H6. Build a bus line with two stops in a town and wait for its name (LC), then add a stop at an
      industry: it turns into WK a few seconds later. Click another role: more stops don't change it.
- [ ] H2. Add a stop to a line: its route part changes a few seconds later.
- [ ] H5. With Name vehicles too on, buy a vehicle for a line: it gets the vehicle pattern a few
      seconds later, and the line keeps its name.
- [ ] H6. Pause the game, build a line and stay in the line creation screen: its name follows about a
      second after each stop (two or more), in a save with many lines too.
- [ ] H3. Line Manager → Auto-Rename lists **Line Name Studio** as a scheme.
- [ ] H4. Start another save: the patterns and codes are there (Same settings in every game), the
      town short names are not.

## Log

Copy every line starting with `[kesso247_line_name_studio]` from
`~/Library/Application Support/Steam/userdata/82275375/3493540/local/crash_dump/stdout.txt`.

## J. The first run in a save

- [ ] J1. Load a save that has lines and never had the mod: after a moment a window says that the lines are
      locked. No name or color changed.
- [ ] J2. Keep them locked, save, load again: the window does not come back. Save and rename all lines leaves
      the old lines, and a new line gets its name.
- [ ] J3. In another such save, Unlock all and open the studio: the studio opens, with no locks.
- [ ] J4. A save where the mod already renamed lines, and a new game with no lines, show no window.
- [ ] J5. Change the pattern in one save and press Save and rename. Load another save that uses the mod: a
      window says how many lines get a new name. Rename now renames them; Later changes nothing.
- [ ] J6. The same with nothing changed, or with only a switch changed: no window.

## K. Version 2.0, steps 1 and 2: undo, Nickname, Via

Use a copy of a save. Nothing below changed a line when the save loaded.

- [ ] K1. Load the save and wait a minute: no line and no vehicle changed its name.
- [ ] K2. Change a pattern, Save and rename all lines, then press Undo in the message at the bottom: every name,
      color and vehicle name is back, and the change is still in the window as an unsaved change.
- [ ] K3. Vehicle paint: before a rename that changes colors, note one vehicle that was never painted, one painted
      in one color and one train whose cars have different colors. After the undo the first is unpainted again, the
      second has its color back, and the train keeps the new color.
- [ ] K4. After a rename, rename one line by hand, lock another and build a third. Tools, Undo the last rename:
      those three stay, the others go back.
- [ ] K5. Rename, save the game, quit, load it: Undo the last rename still works.
- [ ] K6. Line window: type a nickname and press Enter. The button Add the Nickname block to the names shows; press
      it: only this line's name changes. Empty the field: the nickname is gone from the name.
- [ ] K7. The nickname field keeps the keyboard while you type (no camera or shortcut keys), also Esc and right-click.
- [ ] K8. Add the Via block after the Route: a line through a third town shows via and that town, others nothing.

## L. Version 2.0, step 3: numbers per town

- [ ] L1. Number block, Count, In each town: the preview shows the new numbers before the save. The oldest line of
      each role and type in a town gets 001.
- [ ] L2. Without the Route and First town blocks an amber line warns. The same on Vehicle names without Town.
- [ ] L3. A new line gets the next free number of its town. A line whose first stop moves to another town gets a
      number there.
- [ ] L4. A line with Name locked keeps its name, and no other line of its town takes that number.
- [ ] L5. On the whole map again, and Undo: both give sensible numbers.

## M. Version 2.0, step 4: your own roles and rules

- [ ] M1. Roles and names, Roles, + Add a role: set code, name, color and what it works like. It shows in the line window
      (own row), on Line names, Vehicle names and Colors.
- [ ] M2. A role that works like Local shows the direction; one like Shuttle ends at the hub.
- [ ] M3. Roles and names, Rules: Vehicle type Tram and Words in a stop's name "Subway" to the new role. The count and
      the names under it are right (6 lines in the Argentina save).
- [ ] M4. Save: older lines keep their role, a new line that fits gets the new one.
- [ ] M5. Pick every role again says how many lines change, the second click does it, Undo takes it back.
- [ ] M6. Remove the role and save: its lines get another role.
- [ ] M7. Rules with long texts (Cargo, all chips) fit in the window, in English and in Spanish.

## O. Version 2.0: the languages

- [ ] O1. Set the game to German, then to Japanese or Chinese: every text of the mod is in that language, and
      the tooltips break into lines.
- [ ] O2. No button cuts off its text (Russian and German have the longest ones). Measured offline with the
      game's fonts: all of them fit.

## Less work per frame (2.0, and again in 2.1)

Mod Performance Monitor, same save, same place and zoom, Line Manager closed, then open: note Line Name Studio's ms and
Peak before and after. Before the second pass in 2.1 (345 lines, paused, 26 fps, Line Manager closed): 0.40 ms and
3.05 ms.

The waiting times are worked out for 345 lines at 26 fps, where a scan of 45 frames takes 1.7 seconds. They grow with
the number of lines and shrink with more frames per second. They are the same while the game is paused.

- [ ] W0. After loading a save, `stdout.txt` has no `could not load` line from this mod, and the Line names
      button opens its window.
- [ ] W1. With the Line Manager closed, ms and Peak are lower than before.
- [ ] W2. With the Line Manager open and the mouse elsewhere, they stay low; arrows and gliding names still work.
- [ ] W3. A new line gets its name within about 2 seconds after its second stop, and a new one after each further stop.
      This is as fast as before.
- [ ] W4. A stop added to an old line renames it within about 25 seconds (about 10 on average).
- [ ] W5. A bought vehicle gets its name and color within about 40 seconds (about 20 on average).
- [ ] W6. A replaced vehicle gets the line's color again within about 40 seconds on a line with up to 5 vehicles. Every 5
      more vehicles can add 40 seconds.
- [ ] W6b. With Name vehicles too, a replaced vehicle gets its name again in the same time, with the new year. The other
      vehicles of the line keep their names. A name typed by hand for the replaced vehicle itself goes.
- [ ] W6c. A minute or two after the save is loaded, vehicles that were replaced in an earlier session and still had the
      old year have the right one (IC-S-001 in Patagonia). Names typed by hand stay.
- [ ] W7. A line renamed by hand shows Name locked after 20 to 40 seconds: two looks in a row must find the new name.
- [ ] W8. Save and rename all lines, then Undo: both finish, and the names are right.
- [ ] W9. Turning the arrow switch off and on in K247 Control Panel changes the open Line Manager within a second.

## P. Version 2.0: the level of a stop, and the Rules button of a role

Levels come from the game's bridge and tunnel edges, else from the height of the stop above the ground (3 m counts as
on the ground, `levels.NEAR`). The first time a rule asks, `stdout.txt` gets a `level of <stop>` line for every stop
that is not on the ground or is close to the limit.

- [ ] P1. A rule with Level of a stop, Any stop, Underground counts the subway lines; Elevated counts the lines on
      bridges and raised stations. A stop on a hillside or an embankment is On the ground.
- [ ] P1b. All stops: only lines whose every stop fits count. "Any stop is not" means at least one stop isn't, "All
      stops is not" means none is. The same for Words in a stop's name.
- [ ] P2. Ports and airports are On the ground.
- [ ] P3. Roles and names, Roles, Rules in the row of a new role: the Rules list opens with a first rule for that role.
      Again: the same rule is selected, no second one.

## Q. The loop rule shared with Platform Picker

`k247_loop.lua` and `spec/loop_spec.lua` are exact copies of Platform Picker's files. Change them in both mods, never in
one. A line is a loop only when the straight way from its last stop to its first is at most 0.75 of the way out.

- [ ] Q1. A Local line round a block still shows its arrow. A Local line along a bent street gets no CW or CCW.
- [ ] Q2. Save and rename: a Local line that is no longer a loop loses CW or CCW in its name.
- [ ] Q3. With Platform Picker: a line with a direction in its name has the opposite-loop button, one without has not.
- [ ] Q4. A new bus or tram loop inside one town is Local, also when it stops at a station. A shuttle out and back to the
      station, and a loop to a station in another town, are still Shuttle.
- [ ] Q5. Save and rename: a town loop the mod called a Shuttle becomes Local. One whose role you clicked stays.

## R. Version 2.1

- [ ] R1. Load a save with light rail lines and wait a minute: no line changed its name. Light rail lines keep TM, their
      number and their color, also after Save and rename all lines.
- [ ] R2. Roles and names, Rules, Vehicle type: Light rail fits the lines with light rail vehicles (Citylink, Urbos 3, K4000
      and so on), Tram fits the others. The vehicle store's Light Rail filter shows the same vehicles.
- [ ] R3. Roles and names, Rules: a rule from before that said Tram now says Tram or light rail and counts the same lines.
- [ ] R4. Pick every role again opens the list of lines with the role now and the new role. Uncheck two and press
      Change these roles: those two keep their role, the others change, and Undo takes it back.
- [ ] R5. The check boxes follow when you turn the page, search, and press Uncheck all or Check all.
- [ ] R6. Footer, Locked names, Show them (or Tools, Show locked lines): every locked line is there. Click a lock: it
      opens, the line keeps its name, and the row stays. Click again: it is locked again.
- [ ] R7. All texts and buttons fit in the window, also with long line names.

## S. Version 2.2: setups (not run in the game yet)

Use a copy of a save. The files are in `mod_presets/` of the game's local folder.

2026-12-27: Seb tested 2.2 in the game and approved it ("tested properly"), without going through the boxes one by one.

- [ ] S1. The studio has a **Personal Setups** tab. Its list starts with **Kesso's choice**, which has no Overwrite and no Delete button.
- [ ] S2. **Load** on Kesso's choice: the other tabs show its patterns and the SW role (Roles and names, Roles). No line changes
      until **Save and rename all lines**; **Discard changes** goes back.
- [ ] S3. On any tab, **Save as a new setup** (right of the tabs) opens Personal Setups with a name filled in. Change it or not, **Save**: it is in the list, says **Loaded**, and a file `kesso247_names_<name>.lua` is in the folder.
- [ ] S4. Rename it in the list, change something on another tab, **Overwrite** (two clicks), then load Kesso's choice and load
      yours again: the change is there.
- [ ] S5. With an unsaved change that no setup has, **Load** first says **Drop my changes**.
- [ ] S6. Quit the game, start it, load another save: your setups are in its list.
- [ ] S7. Tick **For new games** on one setup, then start a new game: its studio has that setup from the start, and
      Options, **Same settings in every game** is off there. Untick it: the next new game is as before.
- [ ] S8. Copy a setup file under another name that starts with `kesso247_names_`, click the Personal Setups tab again: it is in the list.
- [ ] S9. **Delete** (two clicks): the file is gone, and games that used the setup keep their settings.
- [ ] S10. `stdout.txt` has no `failed`, `could not` or `could no load` lines of this mod.
- [ ] S11. Without K247 Control Panel: Tools has Refresh and Locks, Options has the five switches. All tabs and Save as
      a new setup fit in one row.
- [ ] S12. With K247 Control Panel: Options has a small icon, and a click opens the panel on this mod's page. The window
      stays on the tab it was on. Turn a switch off there, load another tab here: nothing is unsaved.

Revision 12 (new games, Kesso's choice):

- [ ] S13. No setup ticked under **For new games**. Start a new game: after some seconds a window offers Kesso's choice, and
      the settings of your other games when they share theirs. **Yes** loads it (the studio has the SW role); **No**
      leaves the default settings. The window does not come back when the game is loaded again.
- [ ] S14. The same in an old save that never had the mod: the window has the offer and the locks, and no name changes.
- [ ] S15. With a setup ticked under **For new games**, a new game starts with it and no window offers another.
- [ ] S16. Personal Setups, **Load**, then **Back to the default settings**: the other tabs have the defaults, and the setup is
      still in the list. After Save and rename all lines, the lines follow.
- [ ] S17. In a game that keeps its settings to itself, while other games share theirs: the Personal Setups list has **Settings of my
      other games**. Load it, then Save and rename all lines: both games have the same settings.

## X. Roles from both ends (Pick every role again)

- [ ] X1. A truck line from a street stop in a town to a factory, built town first, is Distribution. Built factory first, too.
- [ ] X2. In Patagonia, DL-T-051 (vegetables to Ascensión Station East, next to a crop farm) is not in the list: it stays Distribution.
- [ ] X3. In Patagonia, DL-S-009 (fish to a port next to a canning factory) is in the list as Freight: that factory takes the fish.
- [ ] X4. RG-B-007 (Calle Necochea to The Glassworks) is in the list as Workers.
- [ ] X5. EX-A-001, EX-A-002 and EX-H-001 are not in the list. RG-H-001 (Coronel Dorrego to Castelli) is, as Intercity.
- [ ] X6. SH-B-007 (General Rodríguez to its station) is not in the list. SH-B-004 and SH-B-006 (Napaleofú) are, as Local.
- [ ] X7. After Save and rename all lines, DL-R-008, DL-R-017, DL-R-018, DL-R-022, XF-H-002 and XF-R-002 say Monte Hermoso, not
      Hermoso (the ones with a new role have its code).

## Y. Show changes

2026-12-28: Seb tested it in the game and approved it, without going through the boxes one by one.

- [ ] Y1. Change a pattern, press **Save and rename all lines**. When it is done, **Show changes** is next to Undo. It opens a list: old name, new name (what is new in yellow), role, color, vehicles.
- [ ] Y2. The count above the list fits what changed, and search and the page buttons work. Long names use two lines and are not cut off.
- [ ] Y3. With vehicle names on, **N changed** in a row opens the vehicles of that line. **Back to the lines** goes to the same page and search.
- [ ] Y4. **Back** goes to the tab you came from. **Undo** in the list takes the rename back and closes the list.
- [ ] Y5. Tools, **Show changes** opens the same list, also after the save is loaded again. After Undo it is gray.
- [ ] Y6. FR-T-018 (San Isidro, Logs) and the other lines whose vehicle numbers moved by one: Rename and recolor all lines now, twice, some minutes apart. Show changes lists no vehicle whose only change is its number.
- [ ] Y7. Sell the vehicle with number 02 of a line: the last number takes 02, the others keep theirs. Buy one: it gets the next number.
