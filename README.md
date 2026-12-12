# Squabble

Squabble is a small guessing game for two or four players, built in Godot 4.5.1 with GDScript. One player opens a room and gives it a name, and the others find that room in a list and join it. With two players it is 1 vs 1, and with four players it is 2 vs 2. Each team has one secret number between 1 and 100, picked by the team's captain. Players take turns guessing the other team's number, and every guess gets a hint of too low or too high. The first correct guess wins for the whole team. There are no ties.

I built it as my senior capstone prototype. The goal was a simple, working multiplayer game that I can explain from top to bottom, not a finished product. It runs as two Godot windows on one computer, or on two devices on the same Wi-Fi.

## Running it

Open the project in Godot 4.5.1. To get two players on one computer, go to Debug, then Customize Run Instances, turn on multiple instances and set the count to two. Give each instance its own launch arguments, so the two windows sit side by side and sign in as different players:

```
--position 80,80 -- --profile=player1
--position 760,80 -- --profile=player2
```

Press F5 and both windows open on the title screen. Press Play in each one. A new player lands on the login screen, where they pick a username that nobody else has. In one window choose Create Room, type a room name and open it. In the other window choose Join Room and pick that room from the list. Once both players are in the lobby, the host presses Start Game.

## How it works

**Usernames.** On first launch the player picks a username on the login screen. The game claims it by writing `usernames/<name in lowercase>` with the player's uid. The database rules refuse that write if the name already exists, so two players can't take the same name, even at the same moment. The profile's username must match the claim, so a modified copy of the game can't skip the check. Names are 3 to 14 letters, numbers, `_` or `-`. With no internet, a name is accepted for that session only, because nothing can be saved, so the player picks again and the name is checked the next time they start with internet. Older profiles that never claimed their name get it claimed when they load, and are asked for a new one if it was taken. Inside a room, two players can't share a name either.

**Networking.** The game uses Godot's [high-level multiplayer](https://docs.godotengine.org/en/4.5/tutorials/networking/high_level_multiplayer.html) with an [ENetMultiplayerPeer](https://docs.godotengine.org/en/4.5/classes/class_enetmultiplayerpeer.html). [ENet](http://enet.bespin.org/) is a networking library that sends messages over UDP and adds reliable, in-order delivery on top. The player who opens the room runs the server with [`create_server`](https://docs.godotengine.org/en/4.5/classes/class_enetmultiplayerpeer.html#class-enetmultiplayerpeer-method-create-server). The other player connects with [`create_client`](https://docs.godotengine.org/en/4.5/classes/class_enetmultiplayerpeer.html#class-enetmultiplayerpeer-method-create-client).

**The host decides everything.** The two windows talk through [remote procedure calls](https://docs.godotengine.org/en/4.5/tutorials/networking/high_level_multiplayer.html#remote-procedure-calls) (functions marked `@rpc`). The other players only send requests, such as asking to join or sending a guess. The host checks each request, using [`get_remote_sender_id`](https://docs.godotengine.org/en/4.5/classes/class_multiplayerapi.html#class-multiplayerapi-method-get-remote-sender-id) to see who sent it, then tells both windows what happened. Each team's captain sends the team's secret number to the host, which checks every guess and whose turn it is. A guess sent out of turn is ignored, and neither team sees the other's number until the game is over. Teams follow join order (host, second, third, fourth are teams A, B, A, B), and turns go A, B, A, B.

**Finding a room.** Instead of typing an address, the host broadcasts a short "room open" message once a second with a [PacketPeerUDP](https://docs.godotengine.org/en/4.5/classes/class_packetpeerudp.html). It carries the room's name and how many players are in it. The Join Room screen listens on another port and shows each room as a button. If a room stops sending messages for a few seconds, it drops off the list.

**Saving profiles.** Player profiles are saved in [Firebase Realtime Database](https://firebase.google.com/docs/database/rest/start), using Godot's [HTTPRequest](https://docs.godotengine.org/en/4.5/classes/class_httprequest.html) to call Firebase's web API. Each player [signs in anonymously](https://firebase.google.com/docs/reference/rest/auth#section-sign-in-anonymously) the first time they open the game. The sign-in is [renewed](https://firebase.google.com/docs/reference/rest/auth#section-refresh-token) on later launches, so the same player comes back. A profile holds the player's name, a six-letter player ID, and how many games they have played and won. The [database rules](https://firebase.google.com/docs/database/security) only let a signed-in player read and write their own profile. A copy of the rules is in the `firebase` folder. The game itself, meaning the rooms, the guesses and the secret number, never goes through Firebase. It only travels between the two windows.

**Screens.** Each screen is a scene with its own script. Buttons call functions through Godot [signals](https://docs.godotengine.org/en/4.5/getting_started/step_by_step/signals.html), and screens switch with [`change_scene_to_file`](https://docs.godotengine.org/en/4.5/classes/class_scenetree.html#class-scenetree-method-change-scene-to-file). `Net`, `Profile` and `Firebase` are [autoloads](https://docs.godotengine.org/en/4.5/tutorials/scripting/singletons_autoload.html), so they stay alive when the screen changes.

## What works and what doesn't yet

Right now you can pick a unique username, open and find rooms, join them, wait in the lobby, pick secret numbers, take turns guessing until one team wins, and see the result. The title screen has a How to Play screen with the rules. The main menu shows your username and a level bar in the top right. Clicking that card opens the name screen to change your name: the new name is claimed first, then the old one is released so someone else can use it. Each game gives 10 XP and a win adds 25 more. Level 2 starts at 50 XP, level 3 at 200, and so on (level L starts at 50 x (L-1)^2). XP is saved in your profile and shown on the profile screen and the result screen.

### Look and feel

- **Layout:** each screen is a vertical stack with flexible empty spacers, so the title sits near the top and the buttons sit near the bottom on any phone height. Cards, buttons and bars keep a fixed minimum size, so they never change size when their text changes.
- **Result popup** (`guess_game.gd`, `show_result_popup`): when a game ends, the screen dims and the popup scales in. The title pops and is gold for a win and red for a loss. The XP line then counts up from +0 to what you earned while the bar fills (`animate_xp`). If you cross a level, the bar rolls over, the level number changes and "LEVEL UP!" pops. These are Godot tweens, which animate a value over time.
- **XP and level maths** is in `profile.gd` (`level_for`, `level_start_xp`, `progress_for`), shared by the main menu, profile screen and result popup.
- **Not done yet:** real art, icons and sound. The `assets` and `audio` folders are empty on purpose and planned for later. The host can start with two players (1 vs 1) or four (2 vs 2). A room with four players shows as full and turns anyone else away. If a player leaves mid-game, everyone goes back to the lobby. Usernames are unique and not case-sensitive, so Ana and ana are the same name. Each player's games played and won are saved and come back when the game is reopened.

Levels and experience points are not built yet. The profile and result screens show a faded placeholder for them. A mode picker and a game picker are planned next. The game only works on the same computer or the same Wi-Fi, profiles need an internet connection to be saved, and I have not tested it on real phones yet.

## How the code is organized

| Path | What it does |
|---|---|
| `project.godot` | Project settings. Starts on `scenes/title.tscn` and loads the `Firebase`, `Net` and `Profile` autoloads. |
| `scripts/net.gd` | Opens and joins rooms over ENet, checks join requests, keeps the player list, moves both windows between screens, and announces open rooms. |
| `scripts/room_finder.gd` | Listens for room announcements and keeps the list the Join Room screen shows. |
| `scripts/firebase.gd` | Anonymous sign-in, and reading and writing profiles in the database. |
| `scripts/profile.gd` | The player's unique username, ID and game counts. Claims the username in the database so no two players share one. |
| `scripts/guess_game/guess_rules.gd` | The rules: judging a guess as too low, too high or correct. |
| `scripts/guess_game/guess_game.gd` | The game screen and the messages between host and guest. |
| `scripts/title.gd`, `login.gd`, `how_to_play.gd`, `main_menu.gd`, `create_room.gd`, `join_room.gd`, `lobby.gd`, `profile_screen.gd` | One script per screen. |
| `scenes/` | One scene per screen, plus `theme.tres` with the colours and button styles. |
| `firebase/` | The Firebase project's public settings and a copy of the database rules. The rules in the Firebase console must match this copy, or usernames can't be claimed. |

The code links to the relevant documentation in comments that start with `# Docs:`, next to the built-in functions it relies on.

## References

**Godot 4.5**
- [High-level multiplayer and RPCs](https://docs.godotengine.org/en/4.5/tutorials/networking/high_level_multiplayer.html)
- [ENetMultiplayerPeer](https://docs.godotengine.org/en/4.5/classes/class_enetmultiplayerpeer.html), [MultiplayerAPI](https://docs.godotengine.org/en/4.5/classes/class_multiplayerapi.html), [MultiplayerPeer](https://docs.godotengine.org/en/4.5/classes/class_multiplayerpeer.html)
- [PacketPeerUDP](https://docs.godotengine.org/en/4.5/classes/class_packetpeerudp.html) (room announcements)
- [HTTPRequest](https://docs.godotengine.org/en/4.5/classes/class_httprequest.html), [JSON](https://docs.godotengine.org/en/4.5/classes/class_json.html), [FileAccess](https://docs.godotengine.org/en/4.5/classes/class_fileaccess.html), [data paths (`user://`)](https://docs.godotengine.org/en/4.5/tutorials/io/data_paths.html)
- [SceneTree](https://docs.godotengine.org/en/4.5/classes/class_scenetree.html) (scene changes and timers), [signals](https://docs.godotengine.org/en/4.5/getting_started/step_by_step/signals.html), [autoloads](https://docs.godotengine.org/en/4.5/tutorials/scripting/singletons_autoload.html)
- [RandomNumberGenerator](https://docs.godotengine.org/en/4.5/classes/class_randomnumbergenerator.html), [`clampi` and other global functions](https://docs.godotengine.org/en/4.5/classes/class_@globalscope.html)
- [GDScript basics](https://docs.godotengine.org/en/4.5/tutorials/scripting/gdscript/gdscript_basics.html) and the [GDScript style guide](https://docs.godotengine.org/en/4.5/tutorials/scripting/gdscript/gdscript_styleguide.html), which the naming follows

**ENet**
- [ENet library](http://enet.bespin.org/)

**Firebase**
- [Auth REST API](https://firebase.google.com/docs/reference/rest/auth) (anonymous sign-in and token refresh) and [anonymous authentication](https://firebase.google.com/docs/auth/web/anonymous-auth)
- [Realtime Database REST API](https://firebase.google.com/docs/database/rest/start) and [authenticating REST requests](https://firebase.google.com/docs/database/rest/auth)
- [Realtime Database security rules](https://firebase.google.com/docs/database/security)

## AI use

- **Service:** Claude (Sonnet 5.5) by Anthropic.
- **Nature:** generated and edited code, scenes and documentation at my direction.
- **Scope:** every script (each has an "AI use" note in its header), the scenes, the theme, the project settings, the Firebase database rules, and this README, which Claude drafted. I chose what to build, directed every change, and ran and reviewed the results.
