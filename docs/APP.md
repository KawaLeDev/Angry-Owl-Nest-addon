# The Windows app (officers)

It carries event sign-ups between Discord and the game, so nobody has to copy and paste. **It is optional**: one officer with
the app is enough for the whole guild, and the add-on works the same without it.

## Install it (5 minutes)
You need the guild's Discord bot running, and the add-on **0.50.0** or newer.
1. Download **AngryOwlNestApp.exe** from the link your guild leader gives you. Put it in your **Documents** folder.
2. Double-click it. Windows may say **"Windows protected your PC"**: it does that for apps without a paid certificate.
   Click **More info**, then **Run anyway**. If you got the file from somewhere else, don't.
3. On Discord, type `/app connect`. Copy the code the bot shows you.
4. In the app: paste the code, check the World of Warcraft folder, click **Save**.
5. In the game, type `/reload` twice (only this first time).

The app says **Everything works**. You can close its window: the owl stays next to the clock.

## What it does, and when
- **Discord to game:** the app looks at Discord every minute. The game reads the new sign-ups **when you log in or type
  `/reload`**, then shares them with every member who has the add-on. It is not live: no app can do that.
- **Game to Discord:** sign-ups made in game go to Discord after your next logout or `/reload`.
- In a hurry? Pasting the bot's line in the linked Discord channel still works.

## Is it safe?
- It does not touch the game. It reads what our add-on saved, and writes one small folder: `Interface\AddOns\AngryOwlNest_App`.
- It never asks for a password or a Battle.net login.
- The code opens one private mailbox of our bot, nothing else. Windows keeps it encrypted. Shown it to someone by mistake?
  Type `/app connect` again: the old code stops working.
- All its code is public, in the `companion` folder of this repository.

## Remove it
Untick **Start with Windows**, click **Save**, then **Quit the app**. Delete `AngryOwlNestApp.exe` and the folder
`Interface\AddOns\AngryOwlNest_App`. On Discord, type `/app disconnect`.

# Get add-on updates without doing anything (everybody)
No need for our app: CurseForge does it. In the CurseForge app, once:
1. **Settings** > **Addons** > **Updates**.
2. For World of Warcraft Forever, turn on **Auto Install Updates**.
