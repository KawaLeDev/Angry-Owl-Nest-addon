# Files between the Windows app and the guild's bot (version 1)

Carried by Discord, in one private channel. Each officer has one webhook there; its address is the key.
- **Code**: `NEST1.<webhook id>.<webhook token>.<mailbox message id>.<guild's name in game, base64url>`.
- **Bot to app**: the mailbox message holds one file, `discord.txt`, always up to date. The app reads it every minute.
- **App to bot**: the app posts a message with one file, `game.txt`. The bot applies it, then deletes the message.
- **Both files**: UTF-8, at most 256 KB. First line `NEST-APP 1`, then one change per line, in the chat line format of
  `AngryOwlNest/Modules/DiscordLink.lua` (`[Nest] ... {A1;...}`). Unknown lines are ignored.

Between the app and the add-on, on the officer's PC:
- `Interface/AddOns/AngryOwlNest_App/Inbox.lua`: `AngryOwlNestInbox = { guild = "...", lines = { ... } }`, read at login and /reload.
- `AngryOwlNestOut` in the add-on's SavedVariables: `"guild:<name>"`, then the lines. Written at logout and /reload, only when the
  first file exists.
