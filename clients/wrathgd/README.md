<p align="center">
  <img src="wrathgd_icon.png" alt="WrathGD logo" width="200">
</p>

# WrathGD

A Godot 4.7 client for World of Warcraft 3.3.5a (build 12340) that will play on [AzerothCore](https://github.com/azerothcore/azerothcore-wotlk).
Like [WoWGD](../wowgd), it reads the stock client's MPQs at runtime and ships no Blizzard data.

## Status

Plays: the client logs in, makes a character, quests, fights, groups, rides vehicles and runs the 3.3.5 systems (achievements, calendar, dungeon finder, glyphs, barber shop, guild bank, arenas) on a stock AzerothCore.
One `wowdot` build serves both clients; **Project Settings > wowgd > expansion** is `wotlk` here, which picks the wire build, packet parsers, MPQ chain and the `data/wotlk/` tables.
`game/` links to [`shared/game`](../../shared/game), the GDScript both clients share.
Every screen in [`ui/`](ui) is converted from the 3.3.5a GlueXML and FrameXML.

## Requirements

- Godot 4.7 and the `wowdot` extension built from [`extension/`](../../extension); see the [top-level README](../../README.md#building).
- A 3.3.5a client folder with its `Data` directory, including the locale folder (for example `enUS/`), which carries the DBCs and every string.
  Set **Project Settings > wowgd > client_data_dir** to that `Data` folder.

## Server setup

WrathGD targets the latest AzerothCore `master` with no source changes and no modules.
The client reports itself as the Mac build at login, so a stock `Warden.Enabled = 1` server never starts Warden against it.
The developer server runs from AzerothCore's own `docker-compose.yml` with its published images:

```sh
cd <your azerothcore-wotlk checkout>
docker compose pull
docker compose up -d --no-build
```

`ac-client-data-init` downloads the extracted maps, vmaps, mmaps and DBCs, so the extractors need not run.
A gitignored `.env` moves every port off its default, since the vMaNGOS stack holds those for WoWGD:

| Port | Service |
| --- | --- |
| 3725 | authserver |
| 8095 | worldserver |
| 127.0.0.1:3307 | MySQL |
| 127.0.0.1:7879 | SOAP, once `SOAP.Enabled` is on in `worldserver.conf` |

`acore_auth.realmlist` must name the host's world port (`127.0.0.1`, `8095`), not the container's.
Create the account from the worldserver console (`docker attach ac-worldserver`, detach with ctrl-p ctrl-q): `account create wowgd wowgd`, then `account set gmlevel wowgd 3 -1`.

## Running

Open this folder in Godot and run; `res://game/main.tscn` opens the 3.3.5a login screen.

## Still to do

Most of the WotLK protocol and format code is already in the vendored WoWee sources; what is left is the code that still reads the vanilla layout regardless of the expansion setting.

| Area | Work |
| --- | --- |
| Update fields | `tools/update_fields.py` reports 93 classic names WotLK removed; the game reads none of them now except the honor frame's weekly kill counts, which the 3.3.5 PvP frame replaces. |
| Interface | Every screen is converted from the 3.3.5a FrameXML (`python3 ../wowgd/tools/framexml/convert.py <dump> . tools/framexml/frames.json`), with the rows and panels 3.3.5 builds from Lua declared under `rows` and `graft` in `frames.json`. Not yet wired: the options category lists and the target aura buttons past what the server sends. |
| Features | Gem socketing, the companions and mounts tab, the raid browser, achievement comparison, arena team creation, chat channel moderation and guild rank editing have no frame yet. |

Every `.anim` a model names is read when the model loads; loading them on demand is the open performance item.

## Checks

Run one with `godot --headless --path . tests/<name>.tscn`; each prints `<name>: OK` or the number of failures.
`login_check`, `world_check` and `glue_check` use the developer server as `wowgd` / `wowgd`; the other two only read the archives.

| Check | Covers |
| --- | --- |
| `login_check` | SRP6 against the authserver, the realm list, the RC4 header cipher and the WotLK `CMSG_AUTH_SESSION`, through to `SMSG_CHAR_ENUM`. |
| `world_check` | A throwaway character enters the world, walks, runs a GM command, takes a teleport, gains and loses an aura through `SMSG_AURA_UPDATE`, jumps, learns a spell, fails a cast, queries a quest, takes GM damage through the combat log, and logs out. |
| `model_check` | A character and a creature model: version 264 geometry from the `.skin` beside the model, and a clip whose keys come from a `.anim` beside it. |
| `terrain_check` | An Azeroth and a Northrend tile with MH2O water. |
| `glue_check` | The login screen, every race on the create screen, the world loading round the new character, and the error string for a duplicate name. |
| `transport_check` | Four zeppelin and boat taxi paths dock, with no step over six yards. |

## References

[wowdev.wiki](https://wowdev.wiki/Main_Page) documents the file formats and protocol, mostly against 3.3.5a.
For packet layouts the AzerothCore source is the authority.
