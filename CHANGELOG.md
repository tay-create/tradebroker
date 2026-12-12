# Changelog

## 0.2.0 - 2026-12-12

- Closed the service loop: detect the request, whisper, invite, watch the trade, confirm the tip and thank the customer.
- Tip thanks: any gold received within 10 minutes of serving a customer counts as a tip. The completion message (`ERR_TRADE_COMPLETE`) is handled even when it arrives after the window closes, and the money is checked four times before giving up. The thank-you is sent 5 seconds after the gold is confirmed, once per customer.
- Trade without a tip is counted but not thanked; a trade with a stranger is not treated as a broker trade.
- `/tb tips`, `/tb tips on|off`, `/tb tips test <gold>`, `/tb tips msg <text>` and `/tb tips msg reset`. The default thank-you is in English and uses `{player}`, `{service}` and `{price}`.
- Per-service price and message: `/tb price`, `/tb price <service> <text>`, `/tb msg`, `/tb msg <service> <text>`, with `reset` on both. `{player}`, `{service}` and `{price}` are expanded at send time.
- `/tb services` and `/tb service <id> on|off` to inspect and toggle the catalog.
- Reliability: persistable per-player cooldowns, a blacklist, a daily contact limit, 8 whispers per minute, retry on failed whispers and invites, combat deferral of the queue, cancellation when a newer request supersedes an older one, and invite acceptance counted through `GROUP_ROSTER_UPDATE`.
- New `/tb stats`, `/tb blacklist add|remove|list|clear`, `/tb invite on|off`, `/tb dump spells`.
- Expanded catalog to 27 services, adding shaman (water walking, water breathing, rebirth), druid (mark, rebirth, thorns, innervate), priest (fortitude, shadow protection, resurrection) and rogue (lockpick) coverage.
- Matching only offers services tied at the highest cue score, so fallbacks no longer answer the wrong request; `LFW`/`WTS` advertisements are excluded.
- Saved variables migrated to `dbVersion = 2`; the English thank-you preset is the default in every client language.
- New configuration panel (`/tb ui`): Geral, Serviços, Mensagens, Som, Canais, Limites and Estatísticas tabs, writing the same saved settings as the slash commands. Window position and last tab are stored in `TradeBrokerDB.ui`.
- Panel redesigned after in-game feedback: fields are anchored inside the window, limits are stacked rows instead of overlapping columns, every service row shows its effective price, channels can be picked from the list, and the sound tab explains each control.
- New small on-screen HUD (`/tb hud on|off`): duty state, today's contacts, tips and the last service, movable and saved in `TradeBrokerDB.ui.hudPoint`. Right-click it to open the panel.
- The panel now covers the remaining player actions: HUD toggle, a request test box (same as `/tb test`), and a blacklist clear button. Bare `/tb` opens the panel; `/tb status` still prints the status to chat.
- Verified with a 141-check LuaJIT smoke harness. In-game whisper/invite/trade validation is still pending.

## 0.1.4 - 2026-12-11

- Louder default alert: the bundled chime is now a brighter two-note bell, peak-normalized to -0.1 dB (mean -8 dB) instead of the previous soft sine.
- Added alert volume: every preset (`chime`, `bell`, `alarm`, `auction`, `click`) ships as ten pre-rendered files from 10% to 100%, selected by `TradeBrokerDB.sound.volume`.
- `/tb sound volume`, `/tb sound volume <0-100>` sets or shows the volume; values are rounded to the nearest 10 and 0 mutes.
- `/tb sound test` and `/tb status` now report the volume alongside the preset.
- Custom files still override the preset and use their own level.
- Configuration UI/UX is in scope; see `docs/UI_SCOPE.md`.

## 0.1.2 - 2026-12-11

- Fixed the alert sound: this client plays SoundKit ids or bundled files, not the old `Sound\Interface\...` paths, so the alert was silent.
- The default alert is now a bundled chime (`sounds/alert.ogg`) played through `PlaySoundFile`.
- Presets are now `chime`, `bell`, `alarm`, `auction` and `click`, using SoundKit ids confirmed in this client (6675, 567478, 5275, 856).
- Old preset names (`whisper`, `ping`, `levelup`) migrate automatically.
- `/tb sound test` now reports the active preset and the SoundKit id or file path.
- Custom files still work through `TradeBrokerDB.sound.file`.

## 0.1.1 - 2026-12-11

- Added the found-client alert sound, on by default, played when a request matches and the character can serve it.
- Added `/tb sound`, `/tb sound on|off`, `/tb sound test`, `/tb sound list` and `/tb sound <preset>` with the presets whisper, ping, levelup, auction and click.
- The alert also works in dry run and is suppressed by `/tb test` and by the per-player cooldown.
- `TradeBrokerDB.sound.file` accepts a custom sound path.
- No Discord bridge: the project now stays fully in-game.

## 0.1.0 - 2026-12-11

- Initial foundation for the TradeBroker addon for WoW Forever (Interface 16001).
- Detects the city trade channel by **name** instead of channel index, so `/5`, `/7` and `/9` all work. Patterns are configurable.
- Reads `CHAT_MSG_CHANNEL`, separates requests (LF/need/seek) from sale offers (WTS) and matches 20 seeded services.
- Checks whether the character can actually provide the service: class, level, profession and known spells.
- Dry-run responder: prints the whisper that would be sent and does not whisper or invite until dry run is turned off.
- Adds `/tradebroker`, `/tb` and `/plantao` with `on`, `off`, `dry`, `channels`, `channel`, `test`, `dump`, `status` and `help`.
- Localized in English, Portuguese and Spanish, with English fallback.
