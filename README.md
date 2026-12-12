# TradeBroker

On-duty broker for city trade channels in **WoW Forever (1.60.1 / Interface 16001)**.

TradeBroker watches the city trade channel, recognises service requests (summon,
portal, mage water, enchant, lockpick and so on), checks whether **your own
character** can actually provide the service, then whispers the player an offer
and invites them to the group.

## Status

`0.1.0` — foundation: channel detection, request parsing, capability checks,
dry-run responder. Whisper and invite are implemented but **dry run is on by
default**, so nothing is sent until you turn it off.

## Install

Copy the `TradeBroker` folder into
`World of Warcraft\_forever_\Interface\AddOns\`.

## Commands

| Command | What it does |
| --- | --- |
| `/tb` or `/tb status` | show shift, dry run, channel and limits |
| `/tb on` / `/tb off` | start or stop the duty shift |
| `/tb dry on\|off` | dry run (default on): report only, never send |
| `/tb channels` | list joined channels and which look like city trade |
| `/tb channel <number>` | force a channel |
| `/tb channel auto` | back to automatic detection |
| `/tb test <text>` | simulate a chat line |
| `/tb dump` | your class, professions and services you can offer |
| `/tb help` | command list |

`/tradebroker` and `/plantao` also work.

## How detection works

Channels are matched by **name**, not by index, so `/5`, `/7` or `/9` all work:

```
Trade - City, Comércio - Cidade, Trade (Services), Serviços, Comercial,
Mercado, ...
```

Patterns are stored in `TradeBrokerDB.channel.patterns` and can be extended.

## Capability checks

A service is only offered when:

- the class matches (mage, warlock, priest, paladin, druid, rogue) or the
  profession is learned;
- the level is high enough for level-gated services (portals, tables);
- specific spells are known, when the service defines spell IDs.

## Roadmap

- `0.2.0` — tip thanks on trades, per-service price and message, dynamic recipe
  catalog, configuration panel.
- `0.3.0` — statistics, queue, blacklist, direct whisper answering, channel
  patterns in the UI.
- `1.0.0` — icon, PT/EN/ES polish, docs and CurseForge release.

## License

All rights reserved unless stated otherwise in the repository.
