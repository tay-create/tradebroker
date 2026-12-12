# Configuration UI scope

Panel for TradeBroker, implemented in `TradeBroker/UI.lua` and opened with
`/tb ui`. It writes the same `TradeBrokerDB` fields the slash commands already
use, so nothing changes under the hood.

## Tabs

| Tab | Contents |
| --- | --- |
| **Geral** | duty shift on/off, dry run on/off, invite on/off, skip when grouped, price default |
| **Som** | alert on/off, preset dropdown (`chime`, `bell`, `alarm`, `auction`, `click`), volume slider 0-100, preview button, custom file field |
| **Serviços** | list of catalog services, enable/disable per service, price per service, message preview |
| **Mensagens** | whisper template editor, tip-thanks presets, variable reference (`{player}`, `{service}`, `{price}`) |
| **Canais** | detected channels, trade pattern list, ignored channels, forced channel, re-detect button |
| **Limites** | replies per player (minutes), whispers per minute, per day, blacklist |
| **Estatísticas** | contacts, accepted invites, tips, top services, unanswered requests |

## Controls

- Slash commands remain the source of truth for quick changes; the panel is a
  skin over the same fields.
- Volume slider snaps to the ten pre-rendered steps (0, 10, 20, ..., 100).
- Every control shows the equivalent command in a tooltip, for example
  `/tb sound volume 60`.
- Panel state is saved in `TradeBrokerDB.ui` (window position, last tab).

## Order

1. `0.2.0`: Geral, Serviços, Mensagens, Som, Canais, Limites, Estatísticas (done).
2. `0.3.0`: direct whisper answering and deeper UI polish.
3. `1.0.0`: visual polish, icons and localization review.

## Notes

- No new saved variables outside `TradeBrokerDB`.
- The panel must work with the city auction house closed.
- The volume slider has no effect on a custom file, which plays at its own level.
