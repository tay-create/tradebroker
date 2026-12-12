# Changelog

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
