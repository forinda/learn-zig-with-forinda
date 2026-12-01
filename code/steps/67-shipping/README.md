# Tour

A cycling race in your terminal. Eight riders, a season of courses, chance, and computer riders who pace themselves
and attack on the climbs. You ride one of them.

## Play

Download the archive for your system from the releases page, unpack it, and run `tour` (`tour.exe` on Windows) from
the unpacked folder, in a terminal:

```sh
./tour            # play a season
./tour --help     # what else it can do
./tour --version  # which version this is
```

In a race:

| Key | Does |
|---|---|
| Up / Down | ride harder / easier (effort 1 to 5; above 3 spends energy) |
| Space | pause |
| + / - | speed the clock up / slow it down |
| q | leave the race |

Your season is saved in `save.json` and the best times in `best.bin`, next to where you run it.

## Courses

The courses are the `.txt` files in `courses/`. Copy one, change it, and it's in the next season.

## Build it yourself

You need [Zig](https://ziglang.org/download/) 0.17.0.

```sh
zig build run              # play
zig build test             # every test
zig build stats -- 500     # 500 races simulated, and who won them
zig build board            # the results server: open http://127.0.0.1:8080/
zig build release          # the game for Linux, Windows and macOS, in zig-out/release/
```

## How it was made

Tour is built step by step in the course *Zero to Hero in Zig*: every file here is explained there.
