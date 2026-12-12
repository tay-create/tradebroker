# Changelog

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
