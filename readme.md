# old_propsSet - Advanced Scene & Prop Manager for FiveM

![Preview](preview.gif)

**old_propsSet** is a powerful, highly optimized scene creator and prop manager for FiveM roleplay servers using the ESX Legacy framework. It allows players to dynamically create, edit, save, and share prop groups (e.g., police barricades, camps, accident scenes) directly in-game with absolute precision.

## ✨ Features

* **Gizmo Placement Tool**: Uses `object_gizmo` for precise millimeter placement (X, Y, Z axes and Rotation). No more props floating or clipping through the ground.
* **Smart Relative Offsets**: All child props in a set are calculated relative to the base prop. Move the base prop, and the entire scene moves with it perfectly.
* **Persistent Storage**: Scenes are saved directly to the database and persist through server restarts.
* **Community Sharing**: Players can share their creations with others! Simply share the Set ID, and others can import the exact scene into their own menu.
* **Quick Clean-up**: Easily pack up an entire scene by pressing `X` when standing nearby.
* **Highly Optimized**: 0.00ms resmon at idle. Threads dynamically sleep when not needed.
* **Discord Logging**: Built-in webhook support to log set creations, deletions, and spawns.
* **Server Protections**: Configurable limits to prevent abuse (Max sets per player, global server spawn limits, max props per set).

## 📦 Dependencies

Ensure you have the following resources installed and started before `old_propsSet`:
* [es_extended](https://github.com/esx-framework/esx_core)
* [ox_lib](https://github.com/overextended/ox_lib)
* [oxmysql](https://github.com/overextended/oxmysql)
* [object_gizmo](https://github.com/DemiAutomatic/object_gizmo)

## ⚙️ Installation

1. Download the latest release or clone the repository.
2. Extract the `old_propsSet` folder into your `resources` directory.
3. Import the `old_propsets.sql` file into your server's database.
4. Open `server/main.lua` and add your Discord Webhook URL at the top if you want logs.
5. Configure your limits in `shared/config.lua`.
6. Add `ensure old_propsSet` to your `server.cfg` (make sure it starts **after** its dependencies).

## 🛠️ Configuration

You can adjust the script limits in `shared/config.lua` to balance performance and player freedom:

```lua
Config = {}

Config.MaxSetsPerPlayer = 3   -- Max active sets a single player can spawn at once
Config.MaxSetsGlobal = 30     -- Max total active sets across the entire server
Config.MaxPropsPerSet = 15    -- Maximum number of props allowed inside a single set