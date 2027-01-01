# nugsConsumes changelog

## 0.9.3

- Guarded the class buff reminders against an error that could come up in keystones and
  boss fights, where the game can hide other players' classes.

## 0.9.2

- Two troubleshooting commands, `spec` and `buffs`, are gone. The settings window shows which
  list you're on.

## 0.9.1

- **Works with nugsRaidReady.** From its 0.38.0, nugsRaidReady tells you when you walk into a
  dungeon or raid with consumables still needed, and can point to where these buttons are.
- Fixed an error that could come up as a window closed under your mouse.

## 0.9.0

- **First public release.** A button for each raid consumable you still need, with how many
  you carry. Click it to use it, and it disappears once the buff is up.
- Retail: flask, food, augment rune, weapon oils and stones, rogue poisons, and the class
  buffs your group can cast. WoW Forever: a list for every class and spec.
- One window for the settings and for changing your list. `/ncons` opens it.
- **Works with nugsSuite.** It is listed in the hub, and your settings and changed lists
  travel in a profile string.

## 0.8.1

- **The stronger flask goes first.** With both ranks in your bags, a click used the
  weaker one.
- The options window shows "Tracking N of M" again.
- Removing every item from Food no longer causes an error.
- Food in a category of your own is up when you're Well Fed.
- The row's title stays put as buttons come and go.
- A buff added by spell id shows that spell's icon.
- Long names no longer run into the buttons beside them, and shift-clicking an item into
  the add box no longer opens the split-stack window.

## 0.8.0

- **The nugs look.** The options window and the list editor now share the dark style of
  the other nugs addons: the blue-underlined title bar with a gold title, flat buttons
  and the square checkboxes. Drag either window by its title bar; Escape closes it.
- **Switch any category on or off.** Each category in `/ncons edit` has a box beside
  its name, and the right-hand side has "Track this category". A category you switch
  off gets no button on the row, but its items stay, so ticking it again brings it back
  exactly as it was. Each list keeps its own switches, and "Reset to defaults" turns
  them all back on.
- The options window shows how many categories you're tracking.
- **The row matches too.** Unlocked, it has a slim title bar: the icon, the name in
  gold, the blue underline, and "3 needed" (or a green "all up") on the right. There's
  no background behind the buttons, and they keep their full red and amber borders.
- **Zoomed icons.** The button icons are cropped, so the icon art's own silver frame
  no longer shows inside the coloured border.

## 0.7.1

- **Retail rogues: poisons are tracked,** in addition to the weapon oils. There's one
  button for a lethal poison and one for a non-lethal poison. Each shows while the
  poison is missing or has less than 5 minutes left, and a click casts it. The click
  picks Deadly, Amplifying, Instant, then Wound for lethal, and Atrophic, Numbing, then
  Crippling for non-lethal, using the first one you know. If a poison is running out, the
  click refreshes that same poison. With Dragon-Tempered Blades, the button stays until
  two of each kind are up.

## 0.7.0

- **WoW Forever: a list for every class and spec.** 28 lists, covering flask, food,
  elixirs, weapon oil or stone, and whatever else the spec's guide calls for. Rogue, feral
  (cat) and fury are the same lists as before. The rest come from Wowhead's Forever
  guides.
- **Your talents choose the list:** the tree with the most points. It changes when you
  respec or switch dual spec.
- **Or pick one yourself.** `/ncons edit` has your specs along the top, and Auto goes
  back to following your talents. Bears need to do this, because cat and bear share a
  tree and cat is the one Auto picks. The pick is remembered for each character and
  each half of dual spec.
- Each list keeps its own changes. Changes you'd already made are carried over.
- Mages with a staff get a button for the imbue scroll, and warlocks get one for the
  Spellstone or Firestone. Both go on alongside the weapon oil.
- Fury accepts Flask of Natural Aggression as well as Titans.
- `/ncons spec` says which list you have and why.

## 0.6.1

- Fixed a "blocked action" error when a fight starts. The row's drag guard was trying to
  stop a drag on it in combat, which the game doesn't allow. If you're dragging the row
  when a fight starts, the drag now ends and its position is saved.

## 0.6.0

- **Works on retail.** One list for every class: flask, food, augment rune, and an oil
  or stone for each weapon hand. Click a button to use the best one in your bags.
  Fleeting flasks go first because they're free, and hearty food before plain. A
  whetstone only goes on a blade, a weightstone on a blunt weapon, and shots on a bow
  or gun.
- **Class buffs:** Arcane Intellect, Fortitude, Battle Shout, Mark of the Wild,
  Skyfury and Blessing of the Bronze. Each shows only when someone in your group can
  cast it and you lack it. If you're the one who casts it, it shows while anyone in
  the group lacks it, with the count on the button, and a click casts it.
- Shamans and paladins get no oil button, because their imbues and rites take the
  weapon's oil slot. Earthen dwarves get no food button, because they're always Well Fed.
- In a keystone run or a boss encounter the game hides most buffs from addons, even
  out of combat. The row then shows only class buffs and says so, rather than calling
  your flask missing.
- The list editor scrolls (roll the mouse wheel) for lists longer than ten items.

## 0.5.1

- **The row hides while you're on a flight path,** and comes back when you land. It
  goes back to exactly what it was: if it was hidden (say it only shows in raids),
  landing leaves it hidden.
- Three switches for it in the `/ncons` window, under "Hide the consumables row": while
  flying, in a vehicle, during pet battles. All on to start with. They're the same
  switches every nugs addon has; on Forever a flight path is the one that comes up.

## 0.5.0

- **Edit the lists yourself.** "Edit consumables..." in the `/ncons` window (or
  `/ncons edit`) opens an editor: your class's categories on the left, the chosen
  category's items on the right.
  - Add an item by typing its name, by shift-clicking it in your bags, or by typing a
    buff's spell ID.
  - Remove any item, remove a whole category, or make a new category of your own.
  - "Reset to defaults" puts the class's list back.
  - Your changes are kept on top of the shipped list, so improvements to the shipped
    list still reach you.
  - A class without a list can build one from scratch.
  - Changes made in combat apply when combat ends.
- **Feral druid:** Flask of the Titans and Dragonbreath Chili added.

## 0.4.1

- **Rogue stones are their own buttons now,** in addition to the poisons: a main-hand and
  an off-hand stone. Forever keeps a poison and a stone on the same weapon at once (the
  game reports them in separate slots), so each is tracked on its own.
- **Warrior Strength and Agility** accept the same options as the other classes: Juju
  Power or Elixir of Greater Strength; Elixir of the Mongoose or Elixir of Greater Agility.

## 0.4.0

- **Fury warrior list:** Flask of the Titans, Juju Power, Elixir of the Mongoose, Juju
  Might, Elixir of the Phalanx, Elixir of Minor Force, a stone on each weapon, food
  (Smoked Desert Dumplings, Steaming Stag Steak or Bear Bruscitti) and Dragonbreath Chili.
- **Rogues can use a stone instead of a poison.** Each hand is satisfied by a poison or a
  Dense Sharpening / Weightstone - a weapon holds one of them at a time, so they are
  alternatives. A poison is used first when you carry one.
- **The right stone for the weapon:** a sharpening stone for a blade, a weightstone for a
  mace or staff. One that would not go on the equipped weapon is never used.
- **No off-hand weapon, no off-hand check** - a shield or an empty hand is skipped.
- `/ncons` names the classes with a list: rogue, feral druid, fury warrior.

## 0.3.0

- **Choose where it shows.** `/ncons` opens a small window with checkboxes: Always,
  Dungeons, Raids, PvP (battlegrounds and arenas) - tick any mix. Always overrides the
  rest. Your earlier choice carries over.
- **Lock is in the same window,** and locking now hides the title as well, leaving only
  the buttons. With everything buffed and the row locked, nothing is on screen at all.
  Unlock from `/ncons` (or `/ncons unlock`).
- The window opens in combat too; a change to where it shows takes effect as combat
  ends.

## 0.2.0

- **Only what is still needed.** Once a buff is up its button disappears and the row
  closes up, so what is left on screen is exactly what to click. A buff with under 5
  minutes left comes back. With everything up, only a small "All consumables up" title
  stays, so the row can still be moved and locked.
- **Feral druid list:** Agility, Strength, Attack Power, MP5 (Greater Mageblood /
  Mageblood), HP (Phalanx / Greater Fortitude), weapon buff (Dense Weightstone or Dense
  Sharpening Stone, then Frost Oil) and food.
- **Picked by class.** A rogue gets the rogue list, a druid the feral list; any other
  class shows nothing for now.

## 0.1.0

First version. WoW Forever only.

- **One button per consumable category:** Agility, Strength, Attack Power, Flask, Food,
  Dragonbreath Chili, main-hand and off-hand poison (rogues), Stamina. Any one buff
  from a category counts.
- **Green** when it is up (with the time left), **yellow** under 5 minutes, **red**
  when missing. The number on each button is how many of the best one you carry.
- **Click a button to use the best one in your bags** - poisons go straight onto the
  right weapon.
- **Key Bindings "Use the next missing consumable"** - press it repeatedly to buff up.
- **Lockable:** right-click the title, or `/ncons lock` and `/ncons unlock`.
- Hidden in combat. `/ncons` hides or shows it, `/ncons instance` shows it only in
  dungeons and raids, `/ncons reset` moves it back, `/ncons buffs` lists your buffs.
