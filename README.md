# TradeBroker

On-duty broker for city trade channels in **WoW Forever (1.60.1 / Interface 16001)**.

TradeBroker watches the city trade channel, recognises service requests (summon,
portal, mage water, enchant, lockpick and so on), checks whether **your own
character** can actually provide the service, then whispers the player an offer
and invites them to the group. When the trade closes with gold, it confirms the
tip and thanks the customer after the money is really in your bags.

## Status

`0.2.0` — full service loop: detect the request, whisper, invite, track the
trade, confirm the tip and send the thank-you. It also adds per-service price
and message, daily/hourly limits, a persistent cooldown, a blacklist, recent
customer tracking and basic statistics.

**Dry run is on by default**, so nothing is whispered or invited until you turn
it off.

## Install

Copy the `TradeBroker` folder into
`World of Warcraft\_forever_\Interface\AddOns\`.

## Commands

### Shift and channel

| Command | What it does |
| --- | --- |
| `/tb` | open the configuration panel |
| `/tb status` | show shift, dry run, channel, limits, tips and sound |
| `/tb on` / `/tb off` | start or stop the duty shift |
| `/tb dry on\|off` | dry run (default on): report only, never send |
| `/tb ui` | open the configuration panel (same settings as the commands) |
| `/tb hud on\|off` | small on-screen status HUD (right-click it to open the panel) |
| `/tb channels` | list joined channels and which look like city trade |
| `/tb channel <number>` | force a channel |
| `/tb channel auto` | back to automatic detection |
| `/tb test <text>` | simulate a chat line (never whispers, never plays the sound) |
| `/tb dump` | your class, professions and services you can offer |
| `/tb dump spells` | spellbook APIs and the spells the addon can see |
| `/tb help` | command list |

### Offer, price and message

| Command | What it does |
| --- | --- |
| `/tb services` | list services with price and whether you can offer them |
| `/tb service <id> on\|off` | enable or disable one service |
| `/tb price [service] <text>` | price shown in the offer (`tip` by default) |
| `/tb price <service> reset` | back to the default price |
| `/tb msg [service] <text>` | offer message; `/tb msg default <text>` sets the global one |
| `/tb msg <service> reset` | back to the global message |
| `/tb invite on\|off` | invite after the whisper (default on) |

Placeholders in the offer message: `{player}`, `{service}` and `{price}`.

### Tips and thanks

| Command | What it does |
| --- | --- |
| `/tb tips` | show the tip setting and the current thank-you |
| `/tb tips on\|off` | thank customers after a trade with gold (default on) |
| `/tb tips test <gold>` | preview a thank-you without a trade |
| `/tb tips msg <text>` | edit the thank-you message |
| `/tb tips msg reset` | back to the English preset |

A tip is any gold received in a trade with someone you served in the last 10
minutes. The thank-you is sent **5 seconds** after the money is confirmed, the
same minimum delay used by other trade addons, so the gold is really in your
bags first. Only one thank-you is sent per customer, even if the trade is
repeated.

### Limits, blacklist and stats

| Command | What it does |
| --- | --- |
| `/tb blacklist add\|remove <name>` | never answer that player |
| `/tb blacklist list` | show the list |
| `/tb blacklist clear` | empty the list |
| `/tb stats` | contacts, accepted invites, trades, tips and top services |

Default limits: one reply per player every 10 minutes, at most 8 whispers per
minute and 200 contacts per day. Cooldowns and the blacklist are saved between
sessions.

`/tradebroker` and `/plantao` also work.

## Configuration panel

`/tb ui` opens a movable panel with the same settings as the commands, so
nothing has to be typed in chat:

- **Geral** — duty shift, dry run, invite, skip when grouped, tip thanks and the
  default price.
- **Serviços** — every catalog service with an enable checkbox and its own
  price field.
- **Mensagens** — offer and thank-you messages, variable reference and a live
  preview.
- **Som** — alert on/off, preset, volume slider (10% steps), test button and a
  custom file field.
- **Canais** — detected channels, forced channel and re-detect.
- **Limites** — replies per player, whispers per minute, contacts per day and
  the blacklist.
- **Estatísticas** — contacts, accepted invites, trades, tips, today's counter
  and the top services.

The panel position and last tab are saved in `TradeBrokerDB.ui`. Everything it
changes is visible to the slash commands immediately and the other way around.

## How detection works

Channels are matched by **name**, not by index, so `/5`, `/7` or `/9` all work:

```
Trade - City, Comércio - Cidade, Trade (Services), Serviços, Comercial,
Mercado, ...
```

Patterns are stored in `TradeBrokerDB.channel.patterns` and can be extended.

## Found-client alert

When a request matches and your character can serve it, TradeBroker plays a
short sound so you never miss a client while looking away. It is on by default
and works in dry run too, which makes testing easy.

The default is a **bundled chime**, with every preset pre-rendered at ten
volume steps (10% to 100%). `volume 40` plays `alert_chime_40.ogg`, `volume 90`
plays `alert_chime_90.ogg`, and `volume 0` mutes the alert.

- `/tb sound off` / `/tb sound on` toggles it.
- `/tb sound test` plays it on demand and reports preset, volume and file.
- `/tb sound list` shows the presets and which one is active.
- `/tb sound volume <0-100>` sets the volume; values are rounded to the nearest 10.
- A custom file can be set in `TradeBrokerDB.sound.file`; custom files ignore
  the addon volume and use their own level.

`/tb test` never plays the sound, so simulations stay quiet.

## Capability checks

A service is only offered when:

- the class matches (mage, warlock, priest, paladin, druid, shaman, rogue) or
  the profession is learned;
- the level is high enough for level-gated services (portals, tables, soulwell);
- the spell is known, checked through `IsSpellKnown` first and then by the
  spellbook name; when the client exposes no spell data at all, class/level is
  used as the fallback instead of locking the service out.

Only services tied at the highest match score are offered, so a mage asked for
"water walking" answers with water walking (if possible) instead of conjured
water.

## Roadmap

- `0.2.1` — dynamic recipe catalog for professions, more service cues.
- `0.3.0` — direct whisper answering, deeper trade review and UI polish.
- `1.0.0` — icon, PT/EN/ES polish, docs and CurseForge release.

The configuration panel is implemented; see `docs/UI_SCOPE.md` for the tab
details, including the volume slider bound to the same setting used by
`/tb sound volume`.

## License

All rights reserved unless stated otherwise in the repository.
