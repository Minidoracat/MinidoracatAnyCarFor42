<!-- 指南網址：https://steamcommunity.com/sharedfiles/filedetails/?id=3838984195 -->
<!-- Steam 指南稿源（英文）：MOD 的完整說明以本指南為準，簡介只放摘要。格式、版面與同步方式見 pz-family-docs/release.md「完整說明：Steam 指南」 -->
<!-- 標題：📖 Minidoracat Repair & Dismantle Any Car MP Mod Guide: Part Repair, Dismantling and Sandbox Options -->
<!-- 摘要：Full guide for the mod that repairs and dismantles any vehicle: how to repair parts, repair methods and materials for each part type, Repair All Parts, engine rebuild, part salvage, tire sealant, dismantling vehicles, making keys and removing hotwires, trailer keys and trunk locks, flipping vehicles upright, removing rust, what a multiplayer server checks, sandbox options, known limits and FAQ. -->
=== 🚀 Quick Start
[b]繁體中文版：[/b][url=https://steamcommunity.com/sharedfiles/filedetails/?id=3838984184]Minidoracat Repair & Dismantle Any Car MP 完整說明[/url]

The mod (Steam Workshop):
https://steamcommunity.com/sharedfiles/filedetails/?id=3838982743
[list]
[*] [b]Game version[/b]: Build 42.23.0 or newer. No other mods required.
[*] [b]Modes[/b]: single player, multiplayer and dedicated servers. In multiplayer the server must enable this mod.
[*] [b]Add/remove mid-save[/b]: safe either way. After removal, repaired parts and rebuilt engines stay as they are; the repair methods, salvage recipes and tire sealant from this mod disappear, and intact vehicles go back to vanilla and cannot be dismantled.
[*] [b]Where the menu is[/b]: stand outside a vehicle, right-click it and open "Repair & Dismantle". The last row, "Where to Find Every Feature", lists where everything else is.
[/list]
[h3]Repairing[/h3]
[olist]
[*] [b]Open Vehicle Mechanics[/b]: right-click a vehicle → "Repair & Dismantle" → "Repair Parts (Vehicle Mechanics)". Or press U (default) next to the vehicle.
[*] [b]Right-click a part[/b]: right-click a damaged part, choose "Repair" and pick a method.
[*] [b]Read the tooltip[/b]: hover over a method to see the materials, skills, how much it repairs and the chance of success.
[*] [b]Start[/b]: your character walks to the part and starts the repair.
[/olist]
[h3]Dismantling[/h3]
[olist]
[*] [b]Get the tools[/b]: a welding mask and a full propane torch (10 uses left).
[*] [b]Right-click[/b]: right-click a vehicle → "Repair & Dismantle" → "Dismantle Vehicle".
[*] [b]Confirm[/b]: if items are still inside, you are asked first.
[*] [b]Done[/b]: the vehicle is gone for good and the materials are in one garbage bag where it stood.
[/olist]
=== 🧰 Part Repair
{{img:03-repair-en.jpg}}
[list]
[*] [b]Which parts[/b]: every vehicle part has repair methods, including parts from vehicle mods. When the game starts, parts are sorted into 15 types by name, so new vehicles do not need a mod update.
[*] [b]Repair while installed[/b]: in Vehicle Mechanics, right-click a part and choose "Repair". The option does not appear when the part is at full condition.
[*] [b]Removed parts[/b]: for a part in your inventory, right-click it there and repair it the vanilla way.
[*] [b]Option names[/b]: each option shows the method, such as "Tape It Up" or "Weld". When one method takes different materials, the material is shown in brackets.
[*] [b]Tooltip[/b]: each material and skill shows "have/need". Anything missing is red and marked "(not enough)". The last lines show how much it repairs and the chance of success.
[*] [b]Materials[/b]: just carry them. Materials inside bags in your inventory are taken out before the repair starts.
[*] [b]Walking[/b]: your character walks to the part. For parts under the hood, the hood is opened first and closed afterwards.
[*] [b]Welding[/b]: welding methods equip the propane torch, and put on your welding mask if you carry one.
[*] [b]Brakes and suspension[/b]: remove the tire on that side first. The tooltip says "Remove first:" and which tire.
[*] [b]Parts that already have repairs[/b]: if vanilla or another mod already gives a part repair methods, this mod does not add a second set, and the part keeps its own methods.
[*] [b]Minidoracat Tesla high-voltage battery[/b]: at 0% condition the pack must be replaced. Repair All skips it and saves the materials for other parts. An empty charge is not the same as 0% condition.
[*] [b]Time and XP[/b]: this mod's methods take longer than vanilla ones. A successful repair gives skill XP like vanilla. Both can be changed in the sandbox options.
[/list]
=== 🧰 Repair Methods and Materials
[list]
[*] [b]How to read it[/b]: materials joined with "+" are all needed; "or" means pick one.
[*] [b]Uses[/b]: Duct Tape, Glue, Epoxy, Thread and the propane torch count remaining uses. Other materials count items. The propane torch is called "Welding Torch" in game.
[*] [b]How much it repairs[/b]: within a part type, methods lower in the table usually repair more. When a method takes different materials, the first one listed repairs more. The exact amount depends on your skills; the tooltip shows it.
[/list]
[table]
[tr][th]Part type[/th][th]Method[/th][th]Materials[/th][th]Skills[/th][/tr]
[tr][td]Doors[/td][td]Tape It Up[/td][td]Duct Tape 2[/td][td]Mechanics 1[/td][/tr]
[tr][td]Doors[/td][td]Screw On a Patch[/td][td]Screws 6 + Steel Sheet 1 or Steel Sheet - Small 2[/td][td]Mechanics 2[/td][/tr]
[tr][td]Doors[/td][td]Weld[/td][td]Torch 2 + Steel Sheet 1 or Steel Sheet - Small 2[/td][td]Welding 2, Mechanics 2[/td][/tr]
[tr][td]Hood, trunk lid[/td][td]Tape It Up[/td][td]Duct Tape 2[/td][td]Mechanics 1[/td][/tr]
[tr][td]Hood, trunk lid[/td][td]Screw On a Patch[/td][td]Screws 6 + Steel Sheet 1 or Steel Sheet - Small 2[/td][td]Mechanics 2[/td][/tr]
[tr][td]Hood, trunk lid[/td][td]Weld[/td][td]Torch 2 + Steel Sheet 1 or Steel Sheet - Small 2[/td][td]Welding 1, Mechanics 2[/td][/tr]
[tr][td]Trunks and racks[/td][td]Tape It Up[/td][td]Duct Tape 2[/td][td]Mechanics 1[/td][/tr]
[tr][td]Trunks and racks[/td][td]Screw On a Patch[/td][td]Screws 6 + Steel Sheet 1 or Steel Sheet - Small 2[/td][td]Mechanics 2[/td][/tr]
[tr][td]Trunks and racks[/td][td]Weld[/td][td]Torch 2 + Steel Sheet 1 or Steel Sheet - Small 2[/td][td]Welding 3, Mechanics 2[/td][/tr]
[tr][td]Gas tank[/td][td]Seal with Epoxy[/td][td]Epoxy 2[/td][td]Mechanics 2[/td][/tr]
[tr][td]Gas tank[/td][td]Weld[/td][td]Torch 2 + Steel Sheet 1 or Steel Sheet - Small 2[/td][td]Welding 3, Mechanics 2[/td][/tr]
[tr][td]Armor and bumpers[/td][td]Screw On a Patch[/td][td]Screws 6 + Steel Sheet 1 or Scrap Metal 3[/td][td]Mechanics 2[/td][/tr]
[tr][td]Armor and bumpers[/td][td]Weld[/td][td]Torch 3 + Steel Sheet 1 or Steel Sheet - Small 2[/td][td]Welding 4, Mechanics 2[/td][/tr]
[tr][td]Muffler[/td][td]Tape It Up[/td][td]Duct Tape 3[/td][td]Mechanics 1[/td][/tr]
[tr][td]Muffler[/td][td]Weld[/td][td]Torch 2 + Iron Pipe 1 or Steel Sheet - Small 2[/td][td]Welding 2, Mechanics 2[/td][/tr]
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
[tr][td]Brakes[/td][td]Weld[/td][td]Torch 1 + Steel Sheet - Small 1[/td][td]Welding 2, Mechanics 3[/td][/tr]
[tr][td]Suspension[/td][td]Bolt On New Metal[/td][td]Nuts and Bolts 4 + Steel Rod 1 or Iron Pipe 1[/td][td]Mechanics 4[/td][/tr]
[tr][td]Suspension[/td][td]Weld[/td][td]Torch 2 + Steel Rod 1 or Iron Pipe 1[/td][td]Welding 3, Mechanics 4[/td][/tr]
[tr][td]Battery[/td][td]Rewire[/td][td]Electrical Wire 2 or Scrap Electronics 3[/td][td]Electrical 2, Mechanics 1[/td][/tr]
[tr][td]Other accessories[/td][td]Tape It Up[/td][td]Duct Tape 2[/td][td]Mechanics 1[/td][/tr]
[tr][td]Other accessories[/td][td]Screw On a Patch[/td][td]Screws 4 + Steel Sheet - Small 1 or Scrap Metal 2[/td][td]Mechanics 1[/td][/tr]
[tr][td]Other accessories[/td][td]Weld[/td][td]Torch 1 + Steel Sheet - Small 1[/td][td]Welding 2, Mechanics 1[/td][/tr]
[/table]
[list]
[*] [b]Other accessories[/b]: any part whose name does not match one of the types above.
[/list]
=== 🧰 Repair All Parts
{{img:04-repair-all-en.jpg}}
[list]
[*] [b]Where[/b]: in Vehicle Mechanics, right-click any part and choose "Repair All Parts".
[*] [b]Check the list first[/b]: the tooltip lists the parts it will repair and the method for each (green), then the parts it skips and why (red), such as a missing material or a tire that must come off first. Each list shows up to 12 parts; the rest are counted.
[*] [b]Which parts[/b]: installed parts that are not at full condition and have a repair method, vanilla methods included. Parts with no part item, such as the heater, are repaired too (see the next section).
[*] [b]Which method[/b]: for each part, the method that repairs the most with the materials and skills you have right now.
[*] [b]One at a time[/b]: it repairs one part, then picks the next, counting the materials already used. Parts you no longer have materials for are skipped.
[*] [b]Once per part[/b]: each part is repaired once. If some are still not full, choose "Repair All Parts" again.
[*] [b]If it stops[/b]: if you cancel one of the repairs, or the server rejects one, the remaining parts are not repaired. Choose "Repair All Parts" again.
[/list]
=== 🧰 Engine Rebuild and Heater Repair
[h3]Rebuild Engine[/h3]
{{img:05-rebuild-en.jpg}}
[list]
[*] [b]When it appears[/b]: the engine condition is at 100 (use the vanilla "Repair Engine" first) and engine quality is below 100.
[*] [b]Where[/b]: in Vehicle Mechanics, right-click the engine and choose "Rebuild Engine".
[*] [b]Needs[/b]: a wrench (not used up), Mechanics 5, and Spare Engine Parts: 10 for every 10 quality when your Mechanics is exactly the required level (sandbox option). If this vehicle's vanilla engine repair level is higher than 5, that level is the requirement.
[*] [b]Higher Mechanics uses fewer parts[/b]: each Mechanics level above the requirement uses 10% fewer parts per 10 quality (sandbox option); any fraction of a part counts as a whole part. For a vehicle that needs level 5: 9 parts at level 6, 7 at level 8, 5 at level 10. The tooltip already shows the reduced amount. If you level up during a rebuild, later steps use fewer parts but the total quality stays what was planned when you clicked; the saved parts stay with you, so click again to keep going.
[*] [b]Effect[/b]: one click rebuilds step by step, up to 10 quality per step, until the engine reaches 100 or you run out of parts. With fewer parts than a full step, it rebuilds in proportion (4 parts give 4 quality at exactly the required level); any fraction of a part counts as a whole part. Engine power is recalculated from quality the vanilla way.
[*] [b]Stopping midway[/b]: finished steps are kept, and only their parts are used; the step you stopped does not use any.
[*] [b]Tooltip[/b]: shows "have/need" for the tool, materials and skill, with the parts this click will use, plus the quality before and after and roughly how many seconds it takes.
[/list]
[h3]Repair the Heater and Other Parts With No Part Item[/h3]
[list]
[*] [b]Which parts[/b]: parts you can see in Vehicle Mechanics that are not installed as a part item: the vanilla heater, and similar parts added by vehicle mods (for example an electric car's front trunk). The engine and the lightbar keep their vanilla repairs.
[*] [b]Where[/b]: in Vehicle Mechanics, right-click the part and choose "Repair".
[*] [b]Heater-type parts[/b]: a screwdriver (not used up), Scrap Electronics 2, Electrical Wire 1 and Mechanics 3.
[*] [b]Storage parts[/b]: a screwdriver (not used up), Steel Sheet - Small 1, Screws 4 and Mechanics 2.
[*] [b]Mechanics level[/b]: if this vehicle's vanilla engine repair level is higher than the level above, that level is used.
[*] [b]Effect[/b]: restores 25 + 5 × your Mechanics level condition each time, up to 100.
[*] [b]Note[/b]: the vanilla heater works the same at any condition. This option only restores the condition shown in Vehicle Mechanics; how warm the heater gets stays vanilla.
[/list]
[list]
[*] [b]Both[/b]: your character walks to the part. For a part in the engine bay it opens the hood first and closes it afterwards; a locked hood is unlocked first.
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
[tr][td]Salvage Car Door, Hood, Trunk Lid, Trunk or Rack[/td][td]Torch 3, welding mask[/td][td]Welding 2[/td][td]Steel Sheet - Small[/td][td]Steel Sheet, Steel Sheet - Small, Scrap Metal, Screws[/td][/tr]
[tr][td]Salvage Vehicle Armor[/td][td]Torch 3, welding mask[/td][td]Welding 3[/td][td]Steel Sheet - Small[/td][td]Steel Sheet, Steel Sheet - Small, Scrap Metal, Steel Rod[/td][/tr]
[tr][td]Salvage Gas Tank[/td][td]Torch 2, welding mask[/td][td]Welding 2[/td][td]Scrap Metal[/td][td]Steel Sheet - Small, Scrap Metal, Iron Pipe[/td][/tr]
[tr][td]Salvage Muffler[/td][td]Torch 2, welding mask[/td][td]Welding 1[/td][td]Scrap Metal[/td][td]Iron Pipe, Steel Sheet - Small, Scrap Metal[/td][/tr]
[tr][td]Salvage Brake[/td][td]Torch 1, welding mask[/td][td]Welding 1[/td][td]Scrap Metal[/td][td]Scrap Metal, Nuts and Bolts, Steel Sheet - Small[/td][/tr]
[tr][td]Salvage Suspension[/td][td]Torch 2, welding mask[/td][td]Welding 2[/td][td]Scrap Metal[/td][td]Steel Rod, Scrap Metal, Nuts and Bolts[/td][/tr]
[tr][td]Salvage Vehicle Accessory[/td][td]Torch 1, welding mask[/td][td]Welding 1[/td][td]Scrap Metal[/td][td]Steel Sheet - Small, Scrap Metal, Screws[/td][/tr]
[tr][td]Salvage Car Seat[/td][td]Scissors or a sharp knife[/td][td]—[/td][td]Rag[/td][td]Rag, Leather Strips, Scrap Metal[/td][/tr]
[tr][td]Salvage Car Battery[/td][td]Screwdriver[/td][td]—[/td][td]Scrap Electronics[/td][td]Electrical Wire, Scrap Electronics, Scrap Metal[/td][/tr]
[tr][td]Salvage Glove Box[/td][td]Screwdriver[/td][td]—[/td][td]Scrap Metal[/td][td]Steel Sheet - Small, Scrap Metal, Screws[/td][/tr]
[/table]
=== 🧰 Tire Sealant
{{img:08-sealant-en.jpg}}
[list]
[*] [b]Use[/b]: the "Use Tire Sealant" method for tires. One can, one repair. It needs only Mechanics 1 and repairs more than patching.
[*] [b]Where to find it[/b]: shelves and crates in mechanic shops, car supply stores, gas stations and garages, and in the trunks and glove boxes of mechanic vehicles.
[/list]
=== 🧰 Dismantling a Vehicle
{{img:01-menu-en.jpg}}
[list]
[*] [b]Which vehicles[/b]: all of them. Intact cars and trailers have "Dismantle Vehicle" in the "Repair & Dismantle" right-click menu. Burnt and smashed vehicles show the vanilla "Dismantle Car Wreck".
[*] [b]Tools[/b]: the same as dismantling a wreck in vanilla. One welding mask and 10 uses of a propane torch, which is one full torch. The tooltip lists what you are missing.
[*] [b]Welding requirement[/b]: a sandbox option can require a Welding level to dismantle intact vehicles. The default is none. Wrecks stay vanilla.
[*] [b]Cost[/b]: each vehicle uses 10 torch uses, a whole torch.
[*] [b]Time[/b]: the same as dismantling a wreck in vanilla. Higher Welding is faster. A sandbox option changes the time for intact vehicles.
[*] [b]Materials[/b]: the same metal materials and Welding XP as a vanilla wreck. Higher Welding gives more.
[*] [b]Where they go[/b]: all materials are in one garbage bag where the vehicle stood. The bag name ends with the account name of the player who dismantled the vehicle. The Ground list in your inventory shows only the bag; the materials are inside it.
[*] [b]Why one bag[/b]: one vehicle can give anywhere from a dozen to several hundred materials. Spread on the ground, that many items make the game lag for nearby players. In one bag, the ground gets only one more item.
[*] [b]Taking them out[/b]: with many materials the bag is too heavy to pick up. Stand next to it, open your inventory, click the bag icon and take the materials out.
[*] [b]With Minidoracat Cleaner[/b]: if the server runs it with "Track who dropped and handled items" on, the bag and every material in it record that player. Hover over an item to see it. The mod also works without it.
[/list]
{{img:11-bag-en.jpg}}
[h3]Remove Parts, Then Dismantle[/h3]
{{img:06-strip-en.jpg}}
[list]
[*] [b]Where[/b]: right-click an intact vehicle → "Repair & Dismantle" → "Remove Parts, Then Dismantle".
[*] [b]What it does[/b]: removes every part you are able to remove, one by one, then dismantles the vehicle. This takes a long time.
[*] [b]Parts you cannot remove[/b]: removing follows the vanilla rules. Parts you lack the tools, skills or recipe for, a gas tank that is not empty, and parts vanilla never lets you remove (such as the glove box) stay on the vehicle and are destroyed with it.
[*] [b]Dismantle requirements[/b]: the same as "Dismantle Vehicle", so bring a welding mask and a full propane torch.
[*] [b]If it stops[/b]: if you cancel one of the removals, the rest do not continue and the vehicle is not dismantled. Parts already removed stay with you or on the ground.
[/list]
=== 📦 When Items Are Still Inside
{{img:02-confirm-en.jpg}}
[list]
[*] [b]Confirmation[/b]: if the trunk, glove box or seats still hold items, the mod shows how many first.
[*] [b]After you confirm[/b]: the items are destroyed with the vehicle. They do not drop on the ground, so take out what you want to keep.
[*] [b]If the item count goes up after you confirm[/b]: when the vehicle holds more items than you confirmed, the dismantle stops and the vehicle and items stay. Choose "Dismantle Vehicle" in the right-click menu again to confirm the new count.
[*] [b]Installed parts[/b]: tires, battery, seats and other parts still on the vehicle are destroyed too. Uninstall them first if you want them, or use "Remove Parts, Then Dismantle".
[/list]
=== 🔑 Vehicle Keys
A hotwired vehicle can get its first key. Then remove the hotwire, and from then on the vehicle needs its key to start. You can also copy a vehicle key for a teammate.
[h3]Make a Key[/h3]
[list]
[*] [b]Where[/b]: sit in the driver's seat, open the vehicle radial menu (V by default) and choose "Make a Key".
[*] [b]When it shows up[/b]: the vehicle is hotwired, and there is no key for it in the vehicle (ignition or door) or on you.
[*] [b]Result[/b]: you get a key for this vehicle, named and colored like a vanilla key. The vehicle stays hotwired, so anyone can still start it; choose "Remove Hotwire" next to make the key matter.
[/list]
{{img:09-key-make-en.jpg}}
[h3]Remove Hotwire[/h3]
[list]
[*] [b]Where[/b]: "Remove Hotwire" in the same radial menu.
[*] [b]Result[/b]: the hotwire is gone and the dashboard shows the key ignition again. The vehicle now needs its key to start; anyone without the key has to hotwire it again.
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
[tr][td]Materials[/td][td]1 Small Metal Sheet[/td][td]None[/td][td]1 Small Metal Sheet[/td][/tr]
[tr][td]Time[/td][td]Same as one Rebuild Engine step of 10 quality (600)[/td][td]About the same as hotwiring (200)[/td][td]200[/td][/tr]
[/table]
[list]
[*] [b]When you are missing something[/b]: the radial menu item looks like vanilla's unavailable hotwire item and lists the missing tools, materials or skills, or says to turn the engine off or that you need the key.
[*] [b]File[/b]: a File or a Small File Set both work.
[*] [b]Keys on you[/b]: like starting the engine in vanilla, only keys in your main inventory or on a key ring count; keys inside a bag do not.
[/list]
[h3]Trailer Keys and Trunk Locks[/h3]
A trailer has no driver's seat, so its key is made from "Repair & Dismantle" in the trailer's right-click menu. The key then locks the trunk.
[list]
[*] [b]Make a Trailer Key[/b]: right-click the trailer → "Repair & Dismantle" → "Make a Trailer Key". You need a File (not used up), 1 Small Sheet Metal and Welding 3 (the same sandbox option as Make a Key). Time 600. It does not show while you carry a key for this trailer.
[*] [b]Lock Trailer Trunk[/b]: with this trailer's key on you, choose "Lock Trailer Trunk" in the same menu. While locked, the trunk does not show up in anyone's loot window, yours included.
[*] [b]Unlock Trailer Trunk[/b]: with the key on you, choose "Unlock Trailer Trunk" in the same menu and the trunk shows up again.
[*] [b]Who can open it[/b]: like vanilla vehicle keys, whoever carries the key can open it, no matter who owns the trailer. Only keys in your main inventory or on a key ring count.
[*] [b]Lost the key[/b]: in multiplayer, no new key can be made while the trunk is locked; unlock it with a key first. In single player you can still make one. With Minidoracat Vehicle Manager, the owner of a claimed trailer can make a new key even while it is locked, if they locked it themselves after claiming it (if the menu still says to unlock it first and the Vehicle Manager menu shows "Verify vehicle", choose that first). Admins can get a trailer key with "Get Key" in the vehicle spawn window while standing next to the trailer and facing it.
[*] [b]Animal trailers[/b]: the lock covers the feed trough and the egg box. Animals are not affected.
[/list]
=== 🚗 Flip Vehicles Upright
When a vehicle rolls over, or gets stuck below the ground, use a jack to put it back on the ground.
[list]
[*] [b]Where[/b]: right-click an overturned vehicle → "Repair & Dismantle" → "Flip Vehicle Upright"; for a vehicle that sank into the ground it is "Pull Vehicle Out of the Ground". If it sank too deep to click, right-click the ground near it and choose "Pull Nearby Vehicle Out of the Ground". The radial menu outside a vehicle (V by default) has it too.
[*] [b]You need[/b]: a Jack on you (not used up). Your character walks to the vehicle; the action takes about 10 seconds.
[*] [b]Result[/b]: the vehicle stands on its wheels on the ground, facing the same direction.
[*] [b]When you cannot[/b]: someone is inside, a trailer is attached (detach it first), or the vehicle is being moved. The option turns red and its tooltip says why.
[*] [b]Admins[/b]: no jack and no walking; it happens right away. Admins can still use it when the sandbox option is off.
[/list]
=== 🧽 Remove Rust
When the body of a vehicle is rusty, scrub all of it off with Steel Wool.
[list]
[*] [b]Where[/b]: right-click a rusty vehicle → "Repair & Dismantle" → "Remove Rust". It does not show on a vehicle with no visible rust.
[*] [b]You need[/b]: 5 uses of Steel Wool, which is one full piece. Several partly used pieces add up, and the ones in your bags count. No skill needed, and no XP.
[*] [b]Time[/b]: about 20 seconds for the whole vehicle.
[*] [b]Looks only[/b]: it does not repair parts or change the paint job. Rust that is painted on as part of a paint job is not rust and stays.
[*] [b]When you cannot[/b]: burnt wrecks cannot be cleaned. A tsarslib tow truck cannot be cleaned while it carries a vehicle; unload it first.
[/list]
=== 🌐 Multiplayer Servers
[list]
[*] [b]Server re-check[/b]: the server re-checks every dismantle, part repair (parts with no part item included), engine rebuild, part salvage, key making, hotwire removal, key copy, trailer key and trunk lock, vehicle flip, and rust removal before applying the result.
[*] [b]If a check fails[/b]: a vehicle being dismantled stays and no materials drop; a part being repaired or rebuilt stays the same and no materials are used; no key is made and no material is used; a hotwire being removed stays; a trailer trunk keeps its lock state; a vehicle being flipped stays where it is; rust stays and no Steel Wool is used.
[*] [b]No new network commands[/b]: dismantling, repairs and hotwiring reuse the vanilla actions, so vehicle protection mods that guard those vanilla actions work without changes. Flipping a vehicle upright, the trailer key and trunk lock, and removing rust are this mod's own actions, and they are registered with Minidoracat Vehicle Manager.
[*] [b]Vehicle protection mods[/b]: with Minidoracat Vehicle Manager, a claimed vehicle can only be dismantled by its owner or an admin. Only the owner (someone with permission to manage it) can make a key for it. Removing the hotwire and flipping the vehicle upright need permission to drive it. To flip someone else's claimed vehicle, an admin must turn on the override in Vehicle Manager first. For a claimed trailer, making a key needs permission to manage it, and locking or unlocking the trunk needs trunk permission plus the key. Removing rust from a claimed vehicle needs permission to repair it.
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
[tr][td]Dismantle Loot Multiplier[/td][td]1.0[/td][td]Multiplies the materials you get from dismantling a vehicle or a wreck, from 0 to 10. 1.0 is vanilla.[/td][/tr]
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
[/table]
=== ⚠️ Known Limits
[list]
[*] [b]Stay close[/b]: you can move while dismantling, but the action stops if you go more than about 6 tiles away. For repairs the limit is about 12 tiles.
[*] [b]Passengers and animals[/b]: a vehicle with someone inside, or a trailer with animals, cannot be dismantled. Get them out first.
[*] [b]Only the item count is compared[/b]: if someone takes one item out and puts another in after you confirm, or fills a bag that was already inside, the count does not go up, the dismantle does not stop, and those items are destroyed with the vehicle.
[*] [b]Material bags left behind[/b]: a bag that still has materials in it stays where it is. Minidoracat Cleaner does not remove bags that have items in them. Take all the materials out.
[*] [b]Part types come from names[/b]: parts from vehicle mods are sorted by name. Parts whose name gives no hint go to "Other accessories", so their repair methods may not fit the real part well.
[*] [b]Parts with no part item[/b]: the repair only restores the condition shown in Vehicle Mechanics. The vanilla heater works the same at any condition; whether a vehicle mod's part uses its condition is up to that mod.
[*] [b]Parts with no vehicle type[/b]: some vehicle mods do not give their parts a vehicle type. Parts whose name shows what they are (trunks, roof racks, bullbars, armor, seats and so on) get repair methods. Parts whose name gives no hint, and electric car traction batteries, do not.
[*] [b]No vehicle protection[/b]: this mod does not care who owns a vehicle. To protect your vehicles, use a vehicle protection mod. Without one, anyone who can hotwire a vehicle can also make a key for it and remove the hotwire.
[*] [b]Trailer trunk lock[/b]: like a vanilla door lock, it keeps the trunk out of the loot window. Anyone who carries the key can open it, and without vehicle protection whoever makes the first key can lock it. A locked trailer can still be dismantled. Right when the trunk is locked, a crafting window that is already open may still use materials from it.
[*] [b]Other dismantling mods[/b]: do not enable other mods that change the dismantle action at the same time. The menu shows duplicates and the mods override each other.
[*] [b]Crafting right after leaving a vehicle[/b]: if you craft from the crafting window or an inventory right-click right after getting out, before opening your inventory, vanilla finishes the action without making anything or using materials (vanilla recipes too). Open your inventory once, or walk a few steps away from the vehicle, first. Just waiting does not fix it.
[*] [b]Flipping goes by what the server sees[/b]: in multiplayer, if the server does not see the vehicle as overturned or sunk, nothing happens. If only your screen shows it that way, log out and back in, then look again.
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
[*] The vanilla heater works the same at any condition. "Repair" only restores the condition shown. Use the heater the vanilla way.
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
[/list]
[h3]"Dismantle Vehicle" is red?[/h3]
[list]
[*] Hover over it. The tooltip lists what is missing in red: welding mask, torch uses, Welding level, someone inside, or animals in the trailer.
[/list]
[h3]The action stops halfway?[/h3]
[list]
[*] It stops if the torch leaves your hand, you move too far away, someone enters the vehicle, or the vehicle ends up holding more items than you confirmed.
[/list]
[h3]I only got a garbage bag and no materials?[/h3]
[list]
[*] The materials are inside that bag. Stand next to it, open your inventory and click the bag icon.
[*] If the bag is empty, or there is no bag at all, report it with your mod list. Another mod may be conflicting.
[/list]
[h3]There is no "Flip Vehicle Upright" or "Pull Vehicle Out of the Ground"?[/h3]
[list]
[*] The vehicle has to be overturned (on its side or upside down) or sunk into the ground. A slight tilt does not count.
[*] Only a vehicle that sank at ground level can be pulled out. A vehicle that sank on an upper floor (such as a parking garage deck) or right above a basement is not detected, so the option does not show.
[*] Stand outside the vehicle; it does not show while you are inside one.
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
