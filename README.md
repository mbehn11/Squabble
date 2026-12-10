# Squabble

Squabble is a small two-player guessing game built in Godot 4.5.1 with GDScript. One player opens a room and gives it a name, and the other player finds that room in a list and joins it. Each player picks a secret number between 1 and 100, then they take turns guessing each other's number. Every guess gets a hint of too low or too high, and the first player to guess the other's number wins. There are no ties.

I built it as my senior capstone prototype. The goal was a simple, working multiplayer game that I can explain from top to bottom, not a finished product. It runs as two Godot windows on one computer, or on two devices on the same Wi-Fi.

## Running it

Open the project in Godot 4.5.1. To get two players on one computer, go to Debug, then Customize Run Instances, turn on multiple instances and set the count to two. Give each instance its own launch arguments, so the two windows sit side by side and sign in as different players:

```
--position 80,80 -- --profile=player1
--position 760,80 -- --profile=player2
```

Press F5 and both windows open on the title screen. Press Play in each one and type a name. In one window choose Create Room, type a room name and open it. In the other window choose Join Room and pick that room from the list. Once both players are in the lobby, the host presses Start Game.

## How it works

**Networking.** The game uses Godot's [high-level multiplayer](https://docs.godotengine.org/en/4.5/tutorials/networking/high_level_multiplayer.html) with an [ENetMultiplayerPeer](https://docs.godotengine.org/en/4.5/classes/class_enetmultiplayerpeer.html). [ENet](http://enet.bespin.org/) is a networking library that sends messages over UDP and adds reliable, in-order delivery on top. The player who opens the room runs the server with [`create_server`](https://docs.godotengine.org/en/4.5/classes/class_enetmultiplayerpeer.html#class-enetmultiplayerpeer-method-create-server). The other player connects with [`create_client`](https://docs.godotengine.org/en/4.5/classes/class_enetmultiplayerpeer.html#class-enetmultiplayerpeer-method-create-client).

**The host decides everything.** The two windows talk through [remote procedure calls](https://docs.godotengine.org/en/4.5/tutorials/networking/high_level_multiplayer.html#remote-procedure-calls) (functions marked `@rpc`). The guest only sends requests, such as asking to join or sending a guess. The host checks each request, using [`get_remote_sender_id`](https://docs.godotengine.org/en/4.5/classes/class_multiplayerapi.html#class-multiplayerapi-method-get-remote-sender-id) to see who sent it, then tells both windows what happened. Both secret numbers are sent to the host, which checks every guess and whose turn it is. A guess sent out of turn is ignored, and neither player sees the other's number until the game is over.

**Finding a room.** Instead of typing an address, the host broadcasts a short "room open" message once a second with a [PacketPeerUDP](https://docs.godotengine.org/en/4.5/classes/class_packetpeerudp.html). It carries the room's name and how many players are in it. The Join Room screen listens on another port and shows each room as a button. If a room stops sending messages for a few seconds, it drops off the list.

**Saving profiles.** Player profiles are saved in [Firebase Realtime Database](https://firebase.google.com/docs/database/rest/start), using Godot's [HTTPRequest](https://docs.godotengine.org/en/4.5/classes/class_httprequest.html) to call Firebase's web API. Each player [signs in anonymously](https://firebase.google.com/docs/reference/rest/auth#section-sign-in-anonymously) the first time they open the game. The sign-in is [renewed](https://firebase.google.com/docs/reference/rest/auth#section-refresh-token) on later launches, so the same player comes back. A profile holds the player's name, a six-letter player ID, and how many games they have played and won. The [database rules](https://firebase.google.com/docs/database/security) only let a signed-in player read and write their own profile. A copy of the rules is in the `firebase` folder. The game itself, meaning the rooms, the guesses and the secret number, never goes through Firebase. It only travels between the two windows.

**Screens.** Each screen is a scene with its own script. Buttons call functions through Godot [signals](https://docs.godotengine.org/en/4.5/getting_started/step_by_step/signals.html), and screens switch with [`change_scene_to_file`](https://docs.godotengine.org/en/4.5/classes/class_scenetree.html#class-scenetree-method-change-scene-to-file). `Net`, `Profile` and `Firebase` are [autoloads](https://docs.godotengine.org/en/4.5/tutorials/scripting/singletons_autoload.html), so they stay alive when the screen changes.

## What works and what doesn't yet

Right now you can open and find rooms, join them, wait in the lobby, pick secret numbers, take turns guessing until one player wins, and see the result. A room that already has two players shows as full and turns anyone else away. Names are required, and each player's games played and won are saved and come back when the game is reopened.

Levels and experience points are not built yet. The profile and result screens show a faded placeholder for them. Rooms hold two players for now, and I'd like to support up to four later. The game only works on the same computer or the same Wi-Fi, profiles need an internet connection to be saved, and I have not tested it on real phones yet.

## How the code is organized

| Path | What it does |
|---|---|
| `project.godot` | Project settings. Starts on `scenes/title.tscn` and loads the `Firebase`, `Net` and `Profile` autoloads. |
| `scripts/net.gd` | Opens and joins rooms over ENet, checks join requests, keeps the player list, moves both windows between screens, and announces open rooms. |
| `scripts/room_finder.gd` | Listens for room announcements and keeps the list the Join Room screen shows. |
| `scripts/firebase.gd` | Anonymous sign-in, and reading and writing profiles in the database. |
| `scripts/profile.gd` | The player's ID, name and game counts. |
| `scripts/guess_game/guess_rules.gd` | The rules: judging a guess as too low, too high or correct. |
| `scripts/guess_game/guess_game.gd` | The game screen and the messages between host and guest. |
| `scripts/title.gd`, `main_menu.gd`, `create_room.gd`, `join_room.gd`, `lobby.gd`, `profile_screen.gd` | One script per screen. |
| `scenes/` | One scene per screen, plus `theme.tres` with the colours and button styles. |
| `firebase/` | The Firebase project's public settings and a copy of the database rules. |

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

I used Claude Code, Anthropic's AI coding agent, with Claude Sonnet 5.5 to generate this version of the project: the scripts, the scenes, the theme, the project settings, the Firebase setup and database rules, and this README. An earlier version of the project was built with Claude Haiku 5.5. Each script starts with a "Generated with Claude Code" line. I chose what to build, directed every change, and ran and reviewed the results.
