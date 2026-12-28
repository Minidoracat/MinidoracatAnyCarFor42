<!-- 指南網址：https://steamcommunity.com/sharedfiles/filedetails/?id=3838984195 -->
<!-- Steam 指南稿源（英文）：MOD 的完整說明以本指南為準，簡介只放摘要。格式、版面與同步方式見 pz-family-docs/release.md「完整說明：Steam 指南」 -->
<!-- 標題：📖 Minidoracat Repair & Dismantle Any Car MP Mod Guide: Part Repair, Dismantling and Sandbox Options -->
<!-- 摘要：Full guide for the mod that repairs and dismantles any vehicle: how to repair parts, repair methods and materials for each part type, Repair All Parts, engine rebuild, part salvage, tire sealant, dismantling vehicles, making keys and removing hotwires, trailer keys and trunk locks, flipping vehicles upright, removing rust, dismantling several cars in a row, what a multiplayer server checks, sandbox options, known limits and FAQ. -->
=== 🚀 Quick Start
[b]繁體中文版：[/b][url=https://steamcommunity.com/sharedfiles/filedetails/?id=3838984184]Minidoracat Repair & Dismantle Any Car MP 完整說明[/url]

The mod (Steam Workshop):
https://steamcommunity.com/sharedfiles/filedetails/?id=3838982743
[list]
[*] [b]Game version[/b]: the current stable Build 42. No other mods required. On an older version, update the game first.
[*] [b]Modes[/b]: single player, multiplayer and dedicated servers. In multiplayer the server must enable this mod.
[*] [b]Adding it mid-save[/b]: works fine.
[*] [b]What you lose if you remove it[/b]:
[list]
[*] Tire Sealant: disappears when the save loads. Once you save after that, putting the mod back does not restore it.
[*] Trailer trunk locks: stop working, so anyone can open the trunk.
[*] This mod's repair methods and salvage recipes: gone, and intact vehicles can no longer be dismantled.
[/list]
[*] [b]What stays the same after removal[/b]: repaired parts and rebuilt engines stay as they are. Dismantled vehicles do not come back.
[*] [b]Where the menu is[/b]: stand outside a vehicle, right-click it and open "Repair & Dismantle". Hover over "Where to Find Every Feature" to see where everything else is.
[*] [b]Other players' safehouses[/b]: in multiplayer, "Repair & Dismantle" does not show if the spot you click is inside a safehouse you do not belong to.
[/list]
[h3]Repairing[/h3]
[olist]
[*] [b]Open Vehicle Mechanics[/b]: right-click a vehicle → "Repair & Dismantle" → "Repair Parts (Vehicle Mechanics)". Or press U (default) next to the vehicle.
[*] [b]Right-click a part[/b]: right-click a damaged part, choose "Repair" and pick a method. Hover over a method to see the materials, skills, how much it repairs and the chance of success.
[/olist]
[h3]Dismantling[/h3]
[olist]
[*] [b]Get the tools[/b]: a Welder Mask and a full Welding Torch (10 uses left).
[*] [b]Right-click[/b]: right-click a vehicle → "Repair & Dismantle" → "Dismantle Vehicle". If items are still inside, you are asked first.
[*] [b]Done[/b]: the vehicle is gone for good and the materials are in one garbage bag where it stood.
[/olist]
=== 🧰 Part Repair
{{img:repair-part-en.gif}}
[i]"Tape It Up" on a roof rack takes its condition from 40% to 54%.[/i]
[list]
[*] [b]Where[/b]: in Vehicle Mechanics, right-click a part and choose "Repair". It does not appear at full condition. For a removed part, right-click it in your inventory.
[*] [b]Which parts[/b]: most vehicle parts have repair methods, including parts from vehicle mods. Parts are sorted into 15 types by name, so new vehicle mods usually work right away. For the few parts that have none, see "Known Limits".
[*] [b]Materials[/b]: just carry them; bags in your inventory count. Welding methods equip the Welding Torch, and put on your Welder Mask if you carry one.
[*] [b]Brakes and suspension[/b]: remove the tire on that side first.
[*] [b]Parts that already have repairs[/b]: if vanilla or another mod already gives a part repair methods, it keeps those and this mod does not add a second set.
[*] [b]Minidoracat Tesla high-voltage battery[/b]: at 0% condition the pack must be replaced. Repair All skips it and saves the materials for other parts. An empty charge is not the same as 0% condition.
[*] [b]If a repair fails[/b]: the materials are still used up and the part loses 1 more condition. The tooltip shows the chance of success.
[*] [b]Repeated repairs restore less[/b]: each successful repair on the same part makes the next one restore less.
[*] [b]Time and XP[/b]: this mod's methods take longer than vanilla ones. A successful repair gives skill XP like vanilla. Both can be changed in the sandbox options.
[/list]
=== 🧰 Repair Methods and Materials
[list]
[*] [b]How to read it[/b]: you need the materials on both sides of "+"; "or" means pick one of the two next to it. For example, "Screws 6 + Steel Sheet 1 or Steel Sheet - Small 2" always takes 6 Screws, plus either 1 Steel Sheet or 2 Steel Sheet - Small.
[*] [b]Uses[/b]: Duct Tape, Glue, Epoxy, Thread and the Welding Torch count remaining uses. Other materials count items.
[*] [b]How much it repairs[/b]: within a part type, methods lower in the table usually repair more. When a method takes different materials, the first one listed repairs more. The exact amount depends on your skills; the tooltip shows it.
[/list]
[table]
[tr][th]Part type[/th][th]Method[/th][th]Materials[/th][th]Skills[/th][/tr]
[tr][td]Doors[/td][td]Tape It Up[/td][td]Duct Tape 2[/td][td]Mechanics 1[/td][/tr]
[tr][td]Doors[/td][td]Screw On a Patch[/td][td]Screws 6 + Steel Sheet 1 or Steel Sheet - Small 2[/td][td]Mechanics 2[/td][/tr]
[tr][td]Doors[/td][td]Weld[/td][td]Welding Torch 2 + Steel Sheet 1 or Steel Sheet - Small 2[/td][td]Welding 2, Mechanics 2[/td][/tr]
[tr][td]Hood, trunk lid[/td][td]Tape It Up[/td][td]Duct Tape 2[/td][td]Mechanics 1[/td][/tr]
[tr][td]Hood, trunk lid[/td][td]Screw On a Patch[/td][td]Screws 6 + Steel Sheet 1 or Steel Sheet - Small 2[/td][td]Mechanics 2[/td][/tr]
[tr][td]Hood, trunk lid[/td][td]Weld[/td][td]Welding Torch 2 + Steel Sheet 1 or Steel Sheet - Small 2[/td][td]Welding 1, Mechanics 2[/td][/tr]
[tr][td]Trunks and racks[/td][td]Tape It Up[/td][td]Duct Tape 2[/td][td]Mechanics 1[/td][/tr]
[tr][td]Trunks and racks[/td][td]Screw On a Patch[/td][td]Screws 6 + Steel Sheet 1 or Steel Sheet - Small 2[/td][td]Mechanics 2[/td][/tr]
[tr][td]Trunks and racks[/td][td]Weld[/td][td]Welding Torch 2 + Steel Sheet 1 or Steel Sheet - Small 2[/td][td]Welding 3, Mechanics 2[/td][/tr]
[tr][td]Gas tank[/td][td]Seal with Epoxy[/td][td]Epoxy 2[/td][td]Mechanics 2[/td][/tr]
[tr][td]Gas tank[/td][td]Weld[/td][td]Welding Torch 2 + Steel Sheet 1 or Steel Sheet - Small 2[/td][td]Welding 3, Mechanics 2[/td][/tr]
[tr][td]Armor and bumpers[/td][td]Screw On a Patch[/td][td]Screws 6 + Steel Sheet 1 or Scrap Metal 3[/td][td]Mechanics 2[/td][/tr]
[tr][td]Armor and bumpers[/td][td]Weld[/td][td]Welding Torch 3 + Steel Sheet 1 or Steel Sheet - Small 2[/td][td]Welding 4, Mechanics 2[/td][/tr]
[tr][td]Muffler[/td][td]Tape It Up[/td][td]Duct Tape 3[/td][td]Mechanics 1[/td][/tr]
[tr][td]Muffler[/td][td]Weld[/td][td]Welding Torch 2 + Iron Pipe 1 or Steel Sheet - Small 2[/td][td]Welding 2, Mechanics 2[/td][/tr]
[tr][td]Seats[/td][td]Tape It Up[/td][td]Duct Tape 2[/td][td]Mechanics 1[/td][/tr]
[tr][td]Seats[/td][td]Sew (Leather Strips)[/td][td]Thread 2 + Leather Strips 3[/td][td]Tailoring 2[/td][/tr]
[tr][td]Seats[/td][td]Sew (Denim Strips, Rag)[/td][td]Thread 2 + Denim Strips 3 or Rag 4[/td][td]Tailoring 1[/td][/tr]
[tr][td]Glove box[/td][td]Tape It Up[/td][td]Duct Tape 2 or Glue 2[/td][td]Mechanics 1[/td][/tr]
[tr][td]Windows[/td][td]Tape It Up[/td][td]Duct Tape 3[/td][td]Mechanics 1[/td][/tr]
[tr][td]Windows[/td][td]Replace the Glass[/td][td]Glue 2 + Glass Pane 1[/td][td]Mechanics 3[/td][/tr]
[tr][td]Tires[/td][td]Patch the Tire (Tire Piece)[/td][td]Glue 1 + Tire Piece 1[/td][td]Mechanics 2[/td][/tr]
[tr][td]Tires[/td][td]Patch the Tire (Duct Tape)[/td][td]Glue 1 + Duct Tape 3[/td][td]Mechanics 1[/td][/tr]
[tr][td]Tires[/td][td]Use Tire Sealant[/td][td]Tire Sealant 1[/td][td]Mechanics 1[/td][/tr]
[tr][td]Brakes[/td][td]Bolt On New Metal[/td][td]Nuts and Bolts 2 + Steel Sheet - Small 1 or Scrap Metal 3[/td][td]Mechanics 3[/td][/tr]
[tr][td]Brakes[/td][td]Weld[/td][td]Welding Torch 1 + Steel Sheet - Small 1[/td][td]Welding 2, Mechanics 3[/td][/tr]
[tr][td]Suspension[/td][td]Bolt On New Metal[/td][td]Nuts and Bolts 4 + Steel Rod 1 or Iron Pipe 1[/td][td]Mechanics 4[/td][/tr]
[tr][td]Suspension[/td][td]Weld[/td][td]Welding Torch 2 + Steel Rod 1 or Iron Pipe 1[/td][td]Welding 3, Mechanics 4[/td][/tr]
[tr][td]Battery[/td][td]Rewire[/td][td]Electrical Wire 2 or Scrap Electronics 3[/td][td]Electrical 2, Mechanics 1[/td][/tr]
[tr][td]Other accessories[/td][td]Tape It Up[/td][td]Duct Tape 2[/td][td]Mechanics 1[/td][/tr]
[tr][td]Other accessories[/td][td]Screw On a Patch[/td][td]Screws 4 + Steel Sheet - Small 1 or Scrap Metal 2[/td][td]Mechanics 1[/td][/tr]
[tr][td]Other accessories[/td][td]Weld[/td][td]Welding Torch 1 + Steel Sheet - Small 1[/td][td]Welding 2, Mechanics 1[/td][/tr]
[/table]
[list]
[*] [b]Other accessories[/b]: most parts whose name does not match one of the types above. For the exceptions, see "Known Limits".
[/list]
=== 🧰 Repair All Parts
{{img:repair-all-en.gif}}
[i]Choose "Repair All Parts" once and the damaged parts are repaired one after another.[/i]
[list]
[*] [b]Where[/b]: in Vehicle Mechanics, right-click any part and choose "Repair All Parts".
[*] [b]Check the list first[/b]: in the tooltip, green lists the parts it will repair and how; red lists the parts it skips and why. Each list shows up to 12 parts; the rest are counted.
[*] [b]Which parts[/b]: installed parts that are not at full condition and have a repair method, vanilla methods included. Parts with no part item, such as the heater, are repaired too (see "Engine Rebuild and Heater Repair").
[*] [b]How it repairs[/b]: each part once, with the method that repairs the most using the materials and skills you have. Parts you lack materials for are skipped.
[*] [b]If it stops[/b]: if you cancel one of the repairs, or the server rejects one, the remaining parts are not repaired. Choose "Repair All Parts" again. Do the same if some parts are still not full.
[/list]
=== 🧰 Engine Rebuild and Heater Repair
[h3]Rebuild Engine[/h3]
{{img:rebuild-en.gif}}
[i]Spare Engine Parts raise the engine quality from 90 to 100.[/i]
[list]
[*] [b]When it appears[/b]: the engine condition is at 100 (use the vanilla "Repair Engine" first) and engine quality is below 100.
[*] [b]Where[/b]: in Vehicle Mechanics, right-click the engine and choose "Rebuild Engine".
[*] [b]Needs[/b]: a wrench (not used up), Mechanics 5, and Spare Engine Parts: 10 for every 10 quality when your Mechanics is exactly the required level (sandbox option). If this vehicle's vanilla engine repair level is higher than 5, that level is the requirement.
[*] [b]Higher Mechanics uses fewer parts[/b]: each Mechanics level above the requirement uses 10% fewer parts per 10 quality (sandbox option); any fraction of a part counts as a whole part. For a vehicle that needs level 5: 9 parts at level 6, 7 at level 8, 5 at level 10. The tooltip already shows the reduced amount.
[*] [b]Effect[/b]: one click rebuilds step by step, up to 10 quality per step, until the engine reaches 100 or you run out of parts. With fewer parts than a full step, it rebuilds in proportion (4 parts give 4 quality at exactly the required level).
[*] [b]Mechanics levels up midway[/b]: the rebuild still stops at the quality worked out when you clicked. If that is below 100, choose it again.
[*] [b]Engine power[/b]: recalculated from the vehicle's original setup and the new quality. Power tuned by another mod may be overwritten.
[*] [b]Stopping midway[/b]: finished steps are kept; the step you stopped does not use any parts.
[/list]
[h3]Repair the Heater and Other Parts With No Part Item[/h3]
[list]
[*] [b]Which parts[/b]: parts you can see in Vehicle Mechanics that are not installed as a part item: the vanilla heater, and similar parts added by vehicle mods (for example an electric car's front trunk). The engine and the lightbar keep their vanilla repairs.
[*] [b]Where[/b]: in Vehicle Mechanics, right-click the part and choose "Repair".
[*] [b]Heater-type parts[/b]: a screwdriver (not used up), Scrap Electronics 2, Electrical Wire 1 and Mechanics 3.
[*] [b]Storage parts[/b]: a screwdriver (not used up), Steel Sheet - Small 1, Screws 4 and Mechanics 2.
[*] [b]Mechanics level[/b]: if this vehicle's vanilla engine repair level is higher than the level above, that level is used.
[*] [b]Effect[/b]: restores 25 + 5 × your Mechanics level condition each time, up to 100.
[*] [b]Note[/b]: this option only restores the condition shown in Vehicle Mechanics. The vanilla heater works the same at any condition; whether a vehicle mod's part uses its condition is up to that mod.
[/list]
=== 🧰 Part Salvage
{{img:07-salvage-en.jpg}}
[list]
[*] [b]Where[/b]: with a removed part in your inventory, right-click it and choose the option that starts with "Salvage", such as "Salvage Car Door". Broken parts work too. The part is used up.
[*] [b]Output[/b]: one fixed material, plus 3 rolls for extra materials (sandbox option).
[*] [b]Roll chance[/b]: 40%, plus 3% for each level of Mechanics and of the skill for that part type. Metal parts use Welding, seats use Tailoring, batteries use Electrical and glove boxes use Mechanics.
[*] [b]Parts without salvage[/b]: tires and windows. Tires can be cut with the vanilla recipe.
[/list]
[table]
[tr][th]Recipe[/th][th]Tools[/th][th]Skill[/th][th]Fixed output[/th][th]Extra materials[/th][/tr]
[tr][td]Salvage Car Door, Hood, Trunk Lid, Trunk or Rack[/td][td]Welding Torch 3, Welder Mask[/td][td]Welding 2[/td][td]Steel Sheet - Small[/td][td]Steel Sheet, Steel Sheet - Small, Scrap Metal, Screws[/td][/tr]
[tr][td]Salvage Vehicle Armor[/td][td]Welding Torch 3, Welder Mask[/td][td]Welding 3[/td][td]Steel Sheet - Small[/td][td]Steel Sheet, Steel Sheet - Small, Scrap Metal, Steel Rod[/td][/tr]
[tr][td]Salvage Gas Tank[/td][td]Welding Torch 2, Welder Mask[/td][td]Welding 2[/td][td]Scrap Metal[/td][td]Steel Sheet - Small, Scrap Metal, Iron Pipe[/td][/tr]
[tr][td]Salvage Muffler[/td][td]Welding Torch 2, Welder Mask[/td][td]Welding 1[/td][td]Scrap Metal[/td][td]Iron Pipe, Steel Sheet - Small, Scrap Metal[/td][/tr]
[tr][td]Salvage Brake[/td][td]Welding Torch 1, Welder Mask[/td][td]Welding 1[/td][td]Scrap Metal[/td][td]Scrap Metal, Nuts and Bolts, Steel Sheet - Small[/td][/tr]
[tr][td]Salvage Suspension[/td][td]Welding Torch 2, Welder Mask[/td][td]Welding 2[/td][td]Scrap Metal[/td][td]Steel Rod, Scrap Metal, Nuts and Bolts[/td][/tr]
[tr][td]Salvage Vehicle Accessory[/td][td]Welding Torch 1, Welder Mask[/td][td]Welding 1[/td][td]Scrap Metal[/td][td]Steel Sheet - Small, Scrap Metal, Screws[/td][/tr]
[tr][td]Salvage Car Seat[/td][td]Scissors or a sharp knife[/td][td]—[/td][td]Rag[/td][td]Rag, Leather Strips, Scrap Metal[/td][/tr]
[tr][td]Salvage Car Battery[/td][td]Screwdriver[/td][td]—[/td][td]Scrap Electronics[/td][td]Electrical Wire, Scrap Electronics, Scrap Metal[/td][/tr]
[tr][td]Salvage Glove Box[/td][td]Screwdriver[/td][td]—[/td][td]Scrap Metal[/td][td]Steel Sheet - Small, Scrap Metal, Screws[/td][/tr]
[/table]
=== 🧰 Tire Sealant
{{img:08-sealant-en.jpg}}
[list]
[*] [b]Use[/b]: the "Use Tire Sealant" method for tires. One can, one repair. It needs only Mechanics 1 and repairs more than patching.
[*] [b]Where to find it[/b]: shelves and crates in mechanic shops, car supply stores, gas stations and garages, and in the trunks and glove boxes of mechanic vehicles.
[*] [b]Added mid-save[/b]: containers in places you have already been do not get Tire Sealant right away, so look in places you have not visited yet. If the server respawns loot, it can show up there too.
[/list]
=== 🧰 Dismantling a Vehicle
{{img:dismantle.gif}}
[i]The welding finishes and the whole car becomes one bag of materials on the ground.[/i]
Right-click a vehicle → "Repair & Dismantle" → "Dismantle Vehicle":
{{img:01-menu-en.jpg}}
[list]
[*] [b]Which vehicles[/b]: working cars and trailers can all be dismantled. Vehicles from mods are not limited to certain models, but not every one has been tested.
[*] [b]Burnt and smashed vehicles[/b]: they show the vanilla "Dismantle Car Wreck".
[*] [b]Tools[/b]: one Welder Mask and one full Welding Torch (10 uses; one vehicle uses it up). The tooltip lists what you are missing.
[*] [b]Welding requirement[/b]: a sandbox option can require a Welding level to dismantle intact vehicles. The default is none. Wrecks stay vanilla.
[*] [b]Time and materials[/b]: the same as dismantling a wreck in vanilla, Welding XP included. Higher Welding is faster and gives more. A sandbox option changes the time for intact vehicles.
[*] [b]Where the materials go[/b]: all in one garbage bag where the vehicle stood, so nearby players do not lag from items all over the ground. The bag name ends with the account name of the player who dismantled the vehicle.
[*] [b]Taking them out[/b]: with many materials the bag is too heavy to pick up. Stand next to it, open your inventory, click the bag icon and take the materials out.
[*] [b]With Minidoracat Cleaner[/b]: if the server runs it with "Track who dropped and handled items" on, the bag and every material in it record that player. Hover over an item to see it. The mod also works without it.
[/list]
{{img:11-bag-en.jpg}}
[i]All the materials from one car are in one bag. "test" in the screenshot is the demonstration character's name.[/i]
[h3]Remove Parts, Then Dismantle[/h3]
{{img:06-strip-en.jpg}}
[list]
[*] [b]Where[/b]: right-click an intact vehicle → "Repair & Dismantle" → "Remove Parts, Then Dismantle".
[*] [b]What it does[/b]: removes every part you are able to remove, one by one, then dismantles the vehicle. This takes a long time, and you still need a Welder Mask and a full Welding Torch.
[*] [b]Parts you cannot remove[/b]: parts you lack the tools, skills or recipe for, a gas tank that is not empty, and parts vanilla never lets you remove (such as the glove box) stay on the vehicle and are destroyed with it.
[*] [b]Failed removals[/b]: as in vanilla, removing a part can fail. A part that fails is not tried again and is destroyed with the vehicle. Take off the parts you must keep yourself first.
[*] [b]If it stops[/b]: if you cancel one of the removals, the rest do not continue and the vehicle is not dismantled. Parts already removed stay with you or on the ground.
[/list]
[h3]Drag to Select and Dismantle[/h3]
Pick several nearby cars with the mouse and your character dismantles them one after another.
{{img:12-select-en.jpg}}
[i]Sweep: drag from the first car to the third and every car you cross is selected.[/i]
[olist]
[*] [b]Start selecting[/b]: right-click any nearby car or wreck → "Repair & Dismantle" → "Drag to Select and Dismantle". A bar at the top of the screen shows how many are selected, how many your torches can handle, and roughly how long it takes.
[*] [b]Sweep[/b]: hold the left button on a car and drag. Every car you cross is selected, and a thick line follows the cursor.
[*] [b]Frame[/b]: hold the left button on empty ground and drag. A frame appears on the ground, and every car inside it is selected.
[*] [b]Add or remove[/b]: click a car to add or remove it. Hold Ctrl while dragging to remove the cars you cross or frame.
[*] [b]Start[/b]: letting go only selects. Press "Dismantle" on the bar, or Enter, to begin. If any of them is not a wreck you are asked again, and you have to click "Yes, dismantle" with the mouse, or press X again on a controller.
[/olist]
{{img:13-select-frame-en.jpg}}
[i]Frame: drag from empty ground and the cars inside are added. The numbers are the order they are dismantled in. Cars that are crossed out can't be selected.[/i]
[list]
[*] [b]Sweep or frame?[/b] If the cursor is on a car when you press, it is a sweep; if it touches no car, it is a frame. Ground hidden behind a car counts as that car. The bar tells you which one before you press, and it does not change until you let go.
[*] [b]What counts as selected?[/b] When sweeping, the car you press on always counts; for the others the cursor has to cross the middle part of the car, and brushing the ends or sides does not count. When framing, the center of the car has to be inside the frame.
[*] [b]Range[/b]: cars within 15 tiles, on the same floor, that you can see. Up to 5 at a time.
[*] [b]Cars you can't select[/b]: with items inside, with someone inside, trailers with animals, towing or being towed, a Welding level that is too low, or another player's protected car. They are crossed out with the reason. Dismantle a car with items inside on its own; it asks you first.
[*] [b]Cars you have the key for[/b]: dragging over them does not select them. Click them instead.
[*] [b]Tools[/b]: the same as a single car. Each one uses up a full Welding Torch, and you need a Welder Mask. Each car's materials go in their own bag.
[*] [b]Skipped[/b]: if a car cannot be reached, someone got in, or items were added when its turn comes, it is skipped and the next one starts. The bar shows how many were skipped.
[*] [b]Stopping[/b]: moving, aiming, being attacked or pressing "Stop" ends the whole run. The rest do not continue on their own.
[*] [b]Leaving[/b]: right-click or Esc. Holding right-click aims right away. Selection also ends by itself when a zombie you can see comes within 3 tiles or you get hit.
[*] [b]Controller[/b]: D-pad for the next car, A to add or remove, X to start, B to leave.
[/list]
=== 📦 When Items Are Still Inside
{{img:02-confirm-en.jpg}}
[list]
[*] [b]Confirmation[/b]: if the trunk, glove box or seats still hold items, the mod shows how many first. Only items stored inside count, not installed parts.
[*] [b]Burnt and smashed vehicles[/b]: the vanilla "Dismantle Car Wreck" does not ask first.
[*] [b]After you confirm[/b]: the items are destroyed with the vehicle. They do not drop on the ground, so take out what you want to keep.
[*] [b]If the item count goes up after you confirm[/b]: when the vehicle holds more items than you confirmed, the dismantle stops and the vehicle and items stay. Choose "Dismantle Vehicle" in the right-click menu again to confirm the new count.
[*] [b]Installed parts[/b]: tires, battery, seats and other parts still on the vehicle are destroyed too. Uninstall them yourself first if you want them. "Remove Parts, Then Dismantle" does it for you, but some parts may not come off.
[/list]
=== 🔑 Vehicle Keys
A hotwired vehicle can get its first key. Then remove the hotwire, and by default the vehicle needs its key, or hotwiring again, to start. You can also copy a vehicle key for a teammate.
[h3]Make a Key[/h3]
{{img:key-make-en.gif}}
[i]Choose "Make a Key" in the radial menu, and the vehicle key ends up in your inventory.[/i]
[list]
[*] [b]Where[/b]: sit in the driver's seat, open the vehicle radial menu (V by default) and choose "Make a Key".
[*] [b]When it shows up[/b]: the vehicle is hotwired, and there is no key for it in the vehicle (ignition or door) or on you.
[*] [b]Result[/b]: you get a key for this vehicle, named and colored like a vanilla key. The vehicle stays hotwired, so anyone can still start it; choose "Remove Hotwire" next to make the key matter.
[/list]
[h3]Remove Hotwire[/h3]
[list]
[*] [b]Where[/b]: "Remove Hotwire" in the same radial menu.
[*] [b]Result[/b]: the hotwire is gone and the dashboard shows the key ignition again. The vehicle now needs its key to start; anyone without the key has to hotwire it again.
[*] [b]Exception[/b]: with the vanilla sandbox option "Easy Use" on, vehicles start without a key.
[/list]
[h3]Copy Vehicle Key[/h3]
[list]
[*] [b]Where[/b]: right-click a vehicle key in your inventory and choose "Copy Vehicle Key", or use the crafting window. If you carry several vehicle keys, the one you right-clicked is copied.
[*] [b]Using the crafting window[/b]: the key slot under the needed items starts with the first vehicle key you carry. Check that it is the key you want to copy; if not, press the ⇄ button at the top right of that slot to swap it.
[*] [b]Result[/b]: one more identical key (same vehicle, name and color). The original stays.
[/list]
{{img:10-key-copy-en.jpg}}
[table]
[tr][th][/th][th]Make a Key[/th][th]Remove Hotwire[/th][th]Copy Vehicle Key[/th][/tr]
[tr][td]Needs[/td][td]Engine off, vehicle hotwired, no key for it in the vehicle or on you[/td][td]Engine off, vehicle hotwired, its key on you or in the vehicle[/td][td]The vehicle key in hand (not used up)[/td][/tr]
[tr][td]Skills[/td][td]Welding 3, Mechanics 3 (sandbox options)[/td][td]Electrical 1, Mechanics 2; Burglar needs no skills (same as vanilla hotwiring)[/td][td]Welding 2[/td][/tr]
[tr][td]Tools (not used up)[/td][td]Screwdriver, File[/td][td]Screwdriver[/td][td]File[/td][/tr]
[tr][td]Materials[/td][td]1 Steel Sheet - Small[/td][td]None[/td][td]1 Steel Sheet - Small[/td][/tr]
[tr][td]Time[/td][td]About 12 seconds[/td][td]About 4 seconds[/td][td]About 4 seconds at Welding 2, about 0.2 seconds less per level above that[/td][/tr]
[/table]
[list]
[*] [b]When you are missing something[/b]: the radial menu item cannot be chosen and lists the missing tools, materials or skills, or says to turn the engine off or that you need the key.
[*] [b]File[/b]: a File or a Small File Set both work. Copying a vehicle key does not use it up, but may wear it down.
[*] [b]Can't find the new key[/b]: it goes into your main inventory. If you are carrying too much, it drops at your feet, so check the ground.
[*] [b]Keys on you[/b]: like starting the engine in vanilla, only keys in your main inventory or on a key ring count; keys inside a bag do not.
[/list]
[h3]Trailer Keys and Trunk Locks[/h3]
A trailer has no driver's seat, so its key is made from "Repair & Dismantle" in the trailer's right-click menu. The key then locks the trunk.
[list]
[*] [b]Make a Trailer Key[/b]: right-click the trailer → "Repair & Dismantle" → "Make a Trailer Key". You need a File (not used up), 1 Steel Sheet - Small and Welding 3 (the same sandbox option as Make a Key). It takes about 12 seconds.
[*] [b]When it shows up[/b]: the trailer has no seats and has somewhere to store items, and you do not carry a key for it yet.
[*] [b]Lock and unlock[/b]: with this trailer's key on you, choose "Lock Trailer Trunk" or "Unlock Trailer Trunk" in the same menu. While locked, the trunk does not show up in anyone's loot window, yours included.
[*] [b]Who can open it[/b]: like vanilla vehicle keys, whoever carries the key can open it, no matter who owns the trailer. Only keys in your main inventory or on a key ring count. A claimed trailer also needs permission; see "Multiplayer Servers".
[*] [b]Lost the key[/b]: in multiplayer, no new key can be made while the trunk is locked; unlock it with a key first. In single player you can still make one. With Minidoracat Vehicle Manager, the owner of a claimed trailer can make a new key even while it is locked, if they locked it themselves after claiming it (if the menu still says to unlock it first and the Vehicle Manager menu shows "Verify vehicle", choose that first). Admins can get a trailer key with "Get Key" in the vehicle spawn window while standing next to the trailer and facing it.
[*] [b]Animal trailers[/b]: the lock covers the feed trough and the egg box. Animals are not affected.
[/list]
=== 🚗 Flip Vehicles Upright
{{img:flip-upright.gif}}
[i]Flipping with a jack: the vehicle lands on its wheels, facing the same direction.[/i]
{{img:sunk-recover.gif}}
[i]A vehicle that sank below the ground, with only its shadow showing, can be pulled back up.[/i]
[list]
[*] [b]Where[/b]: right-click an overturned vehicle → "Repair & Dismantle" → "Flip Vehicle Upright"; for a vehicle that sank into the ground, or rests on its belly with its wheels stuck in the ground, it is "Pull Vehicle Out of the Ground".
[*] [b]Sank too deep to click[/b]: stand on the same floor within 6 tiles of the vehicle's center, right-click the ground → "Repair & Dismantle" → "Pull Nearby Vehicle Out of the Ground".
[*] [b]Radial menu[/b]: the radial menu outside a vehicle (V by default) has it too, for the vehicle right next to you.
[*] [b]You need[/b]: a Jack on you (not used up). Your character walks to the vehicle, and the action takes about 10 seconds. In single player, pulling up a vehicle that sank until only its shadow shows needs no walking.
[*] [b]When you cannot[/b]: someone is inside, the vehicle is towing or being towed (detach it first), or it is being moved. The option turns red and its tooltip says why.
[*] [b]Admins[/b]: no jack and no walking; it happens right away. Admins can still use it when the sandbox option is off.
[/list]
=== 🧽 Remove Rust
{{img:derust.gif}}
[i]Before and after: all the rust on the vehicle comes off in one go.[/i]
[list]
[*] [b]Where[/b]: right-click a rusty vehicle → "Repair & Dismantle" → "Remove Rust".
[*] [b]You need[/b]: 5 uses of Steel Wool, which is one full piece. Several partly used pieces add up, and the ones in your bags count. It takes about 20 seconds, needs no skill and gives no XP.
[*] [b]Looks only[/b]: it does not repair parts or change the paint job. Rust that is painted on as part of a paint job is not rust and stays.
[*] [b]The option is missing[/b]: the vehicle has no rust, it has no wheels (such as a burnt wreck), it is a tsarslib tow truck carrying a vehicle (unload it first), or the sandbox option "Remove Vehicle Rust" is off.
[*] [b]The option is red[/b]: you have fewer than 5 uses of Steel Wool, or the vehicle is claimed with Minidoracat Vehicle Manager and you lack the "Repair" permission.
[/list]
=== 🌐 Multiplayer Servers
[list]
[*] [b]Server re-check[/b]: the server re-checks every action in the sections above before applying the result. If a check fails, the vehicle, parts, trunk lock and materials stay as they were. This is different from a failed repair, which uses up the materials.
[*] [b]Vehicle protection mods[/b]: dismantling, repairs and hotwiring reuse the vanilla actions, so mods that guard those vanilla actions work without changes. Flipping a vehicle upright, the trailer key and trunk lock, and removing rust are this mod's own actions, and they are registered with Minidoracat Vehicle Manager.
[*] [b]Vehicles claimed with Minidoracat Vehicle Manager[/b]:
[list]
[*] Dismantle, Make a Key, Make a Trailer Key: only the owner. Sharing cannot grant these.
[*] Removing parts: needs the "Salvage" permission.
[*] Repairs, Rebuild Engine, Remove Rust: need the "Repair" permission.
[*] Remove Hotwire, Flip Vehicle Upright, Pull Vehicle Out of the Ground: need the "Drive" permission.
[*] Lock or unlock a trailer trunk: needs the "Trunk" permission, plus the key on you.
[*] Admins: without the permissions above, first turn on "Override: use any vehicle" on the "Admin" tab of the fleet window.
[/list]
[*] [b]Server log[/b]: the server writes one line per event to the MinidoracatAnyCar log file in the Logs folder:
[list]
[*] Dismantle: account, vehicle type, vehicle id, coordinates, number of parts and number of items inside.
[*] Repairing an installed part with this mod's methods: account, vehicle type, vehicle id, part, method, and condition before and after.
[*] Engine rebuild and repairs of parts with no part item: account, vehicle type, vehicle id, and the value before and after; a rebuild also logs how many Spare Engine Parts it used (one line per step), and the latter logs the part name.
[*] Make a Key, Remove Hotwire, Make a Trailer Key, and locking or unlocking a trailer trunk: account, vehicle type, vehicle id and key id.
[*] Flip Vehicle Upright: account, vehicle type, vehicle id, coordinates, overturned or sunk, whether the player is an admin, and the height before and after.
[*] Remove Rust: account, vehicle type, vehicle id, rust before, and how many uses of Steel Wool it took.
[*] Copy Vehicle Key: account and key id.
[/list]
[/list]
=== ⚙️ Sandbox Options and Defaults
On the "Repair & Dismantle Any Car" page of the sandbox options. In multiplayer the server applies them.
[table]
[tr][th]Option[/th][th]Default[/th][th]Description[/th][/tr]
[tr][td]Dismantle Loot Multiplier[/td][td]1.0[/td][td]Multiplies the materials you get from dismantling a vehicle or a wreck, from 0 to 10. 1.0 is vanilla. 0 gives no materials and no bag, and the vehicle is still gone.[/td][/tr]
[tr][td]Dismantle: Welding Level Required[/td][td]0[/td][td]Welding level needed to dismantle an intact vehicle, from 0 to 10. 0 means no requirement. Wrecks stay vanilla.[/td][/tr]
[tr][td]Dismantle: Time Multiplier[/td][td]1.0[/td][td]Multiplies the time to dismantle an intact vehicle, from 0.1 to 10. 1.0 is the same as a wreck.[/td][/tr]
[tr][td]Part Repair[/td][td]On[/td][td]The repair methods from this mod, Repair All Parts, and the repair of parts with no part item such as the heater. Off leaves only vanilla repairs.[/td][/tr]
[tr][td]Part Repair: Time Multiplier[/td][td]1.0[/td][td]Multiplies the time of this mod's repair methods, from 0.1 to 10.[/td][/tr]
[tr][td]Part Repair: XP Multiplier[/td][td]1.0[/td][td]Multiplies the XP from a successful repair with this mod's methods, from 1 to 10. 1.0 is vanilla.[/td][/tr]
[tr][td]Part Salvage[/td][td]On[/td][td]Lets you break removed parts down into materials.[/td][/tr]
[tr][td]Part Salvage: Loot Multiplier[/td][td]1.0[/td][td]Multiplies the number of extra material rolls, from 0 to 10. 1.0 is 3 rolls.[/td][/tr]
[tr][td]Engine Rebuild[/td][td]On[/td][td]Raise engine quality with Spare Engine Parts once the engine is at full condition.[/td][/tr]
[tr][td]Engine Rebuild: Spare Parts per 10 Quality[/td][td]10[/td][td]Spare Engine Parts used for every 10 quality when your Mechanics is exactly the required level, from 1 to 50. With fewer parts it rebuilds in proportion; any fraction of a part counts as a whole part.[/td][/tr]
[tr][td]Engine Rebuild: Percent Fewer Parts per Mechanics Level[/td][td]10[/td][td]Each Mechanics level above the vehicle's requirement uses this percentage fewer parts, from 0 to 10. 0 = Mechanics does not change it.[/td][/tr]
[tr][td]Vehicle Keys[/td][td]On[/td][td]Make a Key, Remove Hotwire, Copy Vehicle Key, and trailer keys and trunk locks. Off hides all of them, and locked trailer trunks open again.[/td][/tr]
[tr][td]Make a Key: Welding Level Required[/td][td]3[/td][td]Welding level needed to make a key for a hotwired vehicle or a trailer, from 0 to 10.[/td][/tr]
[tr][td]Make a Key: Mechanics Level Required[/td][td]3[/td][td]Mechanics level needed to make a key for a hotwired vehicle, from 0 to 10. Trailers do not need Mechanics.[/td][/tr]
[tr][td]Tire Inflation: Time Multiplier[/td][td]1.0[/td][td]Multiplies the time to inflate a tire with a Tire Pump, from 0.1 to 1, so it can only be made faster. 1.0 is vanilla; 0.5 is twice as fast.[/td][/tr]
[tr][td]Flip Vehicles Upright[/td][td]On[/td][td]Lets players use a Jack to flip an overturned vehicle back onto its wheels, or to pull a vehicle that sank into the ground back up. Off stops regular players; admins can still do it.[/td][/tr]
[tr][td]Remove Vehicle Rust[/td][td]On[/td][td]Lets players scrub the rust off a vehicle with Steel Wool, using 5 uses per vehicle. Looks only: parts are not affected.[/td][/tr]
[tr][td]Dismantle Several Cars in a Row[/td][td]On[/td][td]Pick up to 5 nearby cars with the mouse and dismantle them one after another. Off allows one at a time.[/td][/tr]
[/table]
=== ⚠️ Known Limits
[list]
[*] [b]Stay close[/b]: stay on the same floor as the vehicle. Dismantling and removing rust work within 6 tiles of its center, repairs and trailer trunk locks within 12. Dismantling stops if you walk too far away.
[*] [b]Passengers and animals[/b]: a vehicle with someone inside, or a trailer with animals, cannot be dismantled. Get them out first.
[*] [b]Only the item count is compared[/b]: if someone takes one item out and puts another in after you confirm, or fills a bag that was already inside, the count does not go up, the dismantle does not stop, and those items are destroyed with the vehicle.
[*] [b]Material bags left behind[/b]: they stay where they are, and Minidoracat Cleaner does not remove bags that have items in them. Take all the materials out.
[*] [b]Part types come from names[/b]: parts from vehicle mods are sorted by name. Parts whose name gives no hint go to "Other accessories", so their repair methods may not fit the real part well.
[*] [b]Parts with no vehicle type[/b]: some vehicle mods do not give their parts a vehicle type. Parts whose name shows what they are (trunks, roof racks, bullbars, armor, seats and so on) mostly get repair methods. Parts whose name gives no hint, and electric car traction batteries, do not.
[*] [b]No vehicle protection[/b]: this mod does not care who owns a vehicle. To protect your vehicles, use a vehicle protection mod. Without one, anyone with the skills and tools can make a key for a hotwired vehicle or remove the hotwire.
[*] [b]Trailer trunk lock[/b]: without vehicle protection, whoever makes the first key can lock it. A locked trailer can still be dismantled. Right when the trunk is locked, a crafting window that is already open may still use materials from it.
[*] [b]Other dismantling mods[/b]: do not enable other mods that change the dismantle action at the same time. The menu shows duplicates and the mods override each other.
[*] [b]Crafting right after leaving a vehicle[/b]: if you craft from the crafting window or an inventory right-click right after getting out, before opening your inventory, vanilla finishes the action without making anything or using materials (vanilla recipes too). Open your inventory once, or walk a few steps away from the vehicle, first. Just waiting does not fix it.
[/list]
=== ❓ FAQ
[h3]There is no "Repair" on a part?[/h3]
[list]
[*] The part is already at full condition, or the "Part Repair" sandbox option is off.
[*] Removed parts are repaired by right-clicking them in your inventory.
[/list]
[h3]No "Make a Key" in the radial menu?[/h3]
[list]
[*] Sit in the driver's seat. The vehicle has to be hotwired first.
[*] If there is already a key for it in the vehicle or on you, only "Remove Hotwire" shows. Use "Copy Vehicle Key" for another key.
[*] Check that the "Vehicle Keys" sandbox option is on.
[/list]
[h3]No "Make a Trailer Key" when I right-click a trailer?[/h3]
[list]
[*] If you already carry a key for this trailer, only "Lock Trailer Trunk" or "Unlock Trailer Trunk" shows.
[*] A trailer with nowhere to store items cannot get a key.
[*] A vehicle with seats is not treated as a trailer. For a vehicle with an engine, sit in the driver's seat and use "Make a Key" in the vehicle radial menu. A trailer with seats but no engine cannot get a key either way.
[*] Check that the "Vehicle Keys" sandbox option is on.
[/list]
[h3]A repair option is red?[/h3]
[list]
[*] Hover over it. The tooltip marks the missing materials or skills in red. For brakes and suspension it says which tire to remove first.
[*] If the tooltip says "Another mod does not allow this repair on this vehicle", the mod that adds that vehicle blocks this repair on its vehicles, and this mod does not force it. "Repair All Parts" skips that part and repairs the rest.
[/list]
[h3]There is no "Rebuild Engine"?[/h3]
[list]
[*] Bring the engine condition to 100 first with the vanilla "Repair Engine".
[*] Engine quality is already 100, or the "Engine Rebuild" sandbox option is off.
[/list]
[h3]I repaired the heater but the car is still cold?[/h3]
[list]
[*] The vanilla heater works the same at any condition. "Repair" only restores the condition shown.
[/list]
[h3]There is no salvage option when I right-click a part in my inventory?[/h3]
[list]
[*] Make sure the "Part Salvage" sandbox option is on.
[*] Tires and windows have no salvage recipe. Tires can be cut with the vanilla recipe.
[*] If the option cannot be selected, its tooltip lists the missing tools or skills.
[/list]
[h3]There is no "Dismantle Vehicle" option?[/h3]
[list]
[*] It is inside the "Repair & Dismantle" row. Hover over that row to open it.
[*] Make sure the mod is enabled. In multiplayer the server must enable it too.
[*] Burnt and smashed vehicles show the vanilla "Dismantle Car Wreck" instead.
[*] In multiplayer, the whole "Repair & Dismantle" row is missing if the spot you click is inside a safehouse you do not belong to.
[/list]
[h3]"Dismantle Vehicle" is red?[/h3]
[list]
[*] Hover over it. The tooltip lists what is missing in red: Welder Mask, Welding Torch uses, Welding level, someone inside, animals in the trailer, or the vehicle is claimed with Minidoracat Vehicle Manager and you are not the owner.
[/list]
[h3]The action stops halfway?[/h3]
[list]
[*] It stops if the Welding Torch leaves your hand, you move too far away, someone enters the vehicle, or the vehicle ends up holding more items than you confirmed.
[/list]
[h3]I only got a garbage bag and no materials?[/h3]
[list]
[*] The materials are inside that bag. Stand next to it, open your inventory and click the bag icon.
[*] No bag at all: check the "Dismantle Loot Multiplier" sandbox option first. At 0 there are never any materials, and a very low value can also give nothing.
[*] It keeps happening at a normal multiplier: report it with your mod list. Another mod may be conflicting.
[/list]
[h3]There is no "Flip Vehicle Upright" or "Pull Vehicle Out of the Ground"?[/h3]
[list]
[*] The vehicle has to be overturned (on its side or upside down), sunk into the ground, or resting on its belly with its wheels stuck in the ground. A slight tilt does not count.
[*] Only a vehicle that sank at ground level can be pulled out. A vehicle that sank on an upper floor (such as a parking garage deck) or right above a basement, or got stuck on a ramp, is not detected, so the option does not show.
[*] Stand outside the vehicle; it does not show while you are inside one.
[*] You cannot click the sunken vehicle: stand on the same floor within 6 tiles of its center, right-click the ground → "Repair & Dismantle" → "Pull Nearby Vehicle Out of the Ground".
[*] Check that the sandbox option "Flip Vehicles Upright" is on.
[/list]
[h3]The flip finished but the vehicle did not move?[/h3]
[list]
[*] In multiplayer the server may already see the vehicle upright. Log out and back in and look again; if it is still overturned, do it again.
[*] If someone just got in or drove the vehicle away, the server stops the flip.
[/list]
[h3]I used Dismantle Any Car before. How do I switch?[/h3]
[list]
[*] Disable the old mod and enable this one. Nothing in the save needs fixing.
[*] Set the loot multiplier again on this mod's sandbox page.
[/list]
=== 💬 Feedback
[list]
[*] [b][url=https://github.com/Minidoracat/MinidoracatAnyCarFor42/issues]GitHub Issues[/url][/b]
[*] [b][url=https://discord.gg/Gur2V67]Discord[/url][/b]: please include
[list]
[*] Game mode (single player or multiplayer)
[*] What happened and the steps
[*] Error messages, if any
[/list]
[/list]
