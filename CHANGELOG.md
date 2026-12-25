# Changelog

Newest first. The first release has no entry; entries start with the first version after it. The
mod's name shows only vX.Y; the full vX.Y.Z goes here and in each description's changelog.

## v1.3.1 (revision 6)

- Vehicle colors, Follow the line now works: vehicles get their line's color when you save, when they join a line and when the line's color changes. This also replaces colors you gave them yourself, except on lines with a locked color.

## v1.3.0 (revision 5, uploaded 2026-12-24)

- The Roles list on the Short names tab can now show how the mod picks each role: press How the mod picks a role. The Types list says how a line's type is found.
- Only lines with the Local role now show a direction (CW, CCW or the arrow). Regional and other lines between towns no longer do.
- Regional or Intercity now depends on distance, for every kind of vehicle. A line is Intercity when its two farthest towns are 4 km or more apart, so a long bus line can be Intercity.
- A freight line now gets the Distribution role only when it delivers to a stop that reaches town buildings. A line from a warehouse to any other stop without an industry is Transfer.
- Roles you set yourself stay as they are. To update the roles the mod picked, press Rename and recolor all lines now on the Settings tab. Lines with a locked name don't change.

## v1.2.0 (revision 4, uploaded 2026-12-23)

- A line that goes out and back is now named by the stop where it turns back. The stops A, B, C, D, C, B give A – D, not A – B.
- In the Line Manager, loop lines show a round arrow in place of CW or CCW. The name itself keeps its text.
- Names that are too long for the Line Manager scroll while the mouse is on them, and a tooltip shows the full name.
- You can switch off the arrows and the scrolling on the Settings tab.
- The lists on the Short names tab now all start at the top, so the buttons stay in place when you switch lists.
- Towns, Words and Cargo on the Short names tab now show two columns, so you turn fewer pages.
- Every list on the Short names tab now has a search.
- The Direction block now gets a space by itself when you leave the text around it empty: Tucumán CW, not TucumánCW.
- When you rename a line yourself, the mod now locks its name. Unlock all lines on the Settings tab removes every lock.
- In a save that is new to the mod, your existing lines start locked. A message explains this and offers to unlock them all.
- When your naming settings changed in another game, a message says so when you load a save, and you can rename its lines with one click.
- A bus or tram line that ends at a station, airport or port now gets the Shuttle role also when that hub belongs to another town.
- When line colors are set to Game colors, the line window now says so.
- Whether a line carries passengers or freight now depends on its vehicles, so a truck line no longer turns from Distribution into Regional.
- The vehicle type in a name now comes from the line's vehicles. Trucks and buses on streets with tram tracks no longer get the tram code, and trucks no longer get the bus code.
- The buttons now look like buttons. The name and color locks show an open or closed lock, and the line's role has a check mark.

## v1.1.0 (revision 3, uploaded 2026-12-22)

- Closing the window with right-click or Esc no longer loses your changes. To drop them, press Discard changes.
- The new Save without renaming button keeps your changes in your save and leaves your lines' names alone.
- You can add text before and after the Direction block. It only shows on loop lines.
- You can change the codes and names of vehicle types, for example T to Truck, on Short names, Types.
- You can remove the Number block. Without it, two lines can get the same name.
- The short name fields for towns and cargo now start with the full name, so you can edit it.

## v1.0.1 (revision 2, uploaded 2026-12-21)

- Vehicles that join a line later now get their names.
- Lines that bring workers to an industry now get the Workers role instead of Distribution.
- A new line's name and role are now updated with each stop you add.
