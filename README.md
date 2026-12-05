> **CLAUDE is working on a beautiful rework of this sidebar.**
> This branch (`prototype/sidebar-rework`) rebuilds the whole right sidebar from scratch:
> a new look, generative art, and new utilities. `main` is untouched, so the
> original sidebar stays exactly where it was.

a simple quickshell sidebar for personal use, pretty much done

Mainly inspired by end-4 dotfiles, but also other rices I've seen on reddit.

![rework preview: tasks, agenda, focus, commits, sea](docs/rework-preview.png)

## The rework

[Catppuccin Mocha](https://catppuccin.com/palette), matched to the bar: crust
cards, hairline rules, and one lavender accent. Pinks and blues come from the
dusk-over-the-sea wallpaper. Registration ticks in the card corners and the two
fish pieces come from the [Chaldea](https://chaldea.vercel.app/) widget library
for Quickshell.

**Opening:** the sidebar fades in, then the three cards light up one after
another and their corner ticks draw in. Closing fades it out.

**Masthead**

- A large thin clock, a sixty-tick seconds ruler, the date and a decoding greeting
- Weather from the existing `weatherUtil` cache
- New York, Frankfurt and Bangkok clocks with a day/night mark
- CPU, memory and battery as dot meters, plus uptime
- *Fish in space*: two skeletal, dotted fish that can drift behind it all. They're off by
  default: turn them on with the small fish at the top right, or `F`. The choice is remembered.

**Now playing** (any MPRIS player: Spotify, browsers, mpv…)

- Album art printed as a halftone of dots; hover for the real cover
- A live spectrum from `cava`, drawn in dots
- A tick-ruler seek bar (hover to preview a time, click to seek)
- Shuffle, previous, play/pause, next and loop
- System volume (PipeWire) on a stippled slider, with mute
- Switch between players when several are open; offers to open Spotify when nothing plays
- **Swipe** sideways (two fingers on the touchpad, drag, the marks on the bottom edge, or `/`)
  to **search Spotify**: type, then click a song (or press Enter for the top one) and it
  plays in the Spotify app. See *Spotify search* below.

**Tabs** (`1`–`5`, `PgUp`/`PgDn` or click):

| Tab | What it does |
| --- | --- |
| 01 Tasks | Your `sync-tasks` lists as a ledger: list picker, Open/Done, and the same pop, burst, strike and fly-to-Done animation as before. A **+** in the corner (or `N`) opens a composer. The two fish swim along the bottom. An empty list shows the *resonance sculpture*, a wire ring that moves with your music: bass squeezes it, treble ripples the rim. With nothing playing, it turns slowly |
| 02 Agenda | The khal/vdirsyncer calendar: month grid, events, reminders, tasks for the day, add dialog, sync, notifications |
| 03 Focus | A pomodoro on a sixty-tick watch dial with a session counter (click the time to set minutes), and a stopwatch with laps |
| 04 Commits | Your GitHub year as a stippled contribution field, streak, longest, this week, best day, and a ledger of recent commits across your repositories, private ones included. Click a commit to open it. |
| 05 Sea | *Fish murmuration*, full height. Move the pointer through the school to part it. Speed, pause and restart. |

**Keys** (while the sidebar has focus)

| Where | Keys |
| --- | --- |
| Everywhere | `1`–`5` switch tab · `PgUp` `PgDn` cycle · `P` play/pause · `,` `.` previous/next · `F` fish behind the clock · `/` search Spotify · `Esc` close (or cancel an edit) |
| Tasks | `N` new task · `←` `→` Open/Done · `[` `]` previous/next list |
| Agenda | arrows move the day · `T` today · `N` new event · `V` events/tasks |
| Focus | `Space`/`S` start/pause · `R` reset · `B` focus/break · `L` lap · `←` `→` pomodoro/stopwatch |
| Commits | `R` refresh |
| Sea | `Space` pause · `R` restart · `←` `→` speed |

**IPC**

```sh
qs ipc call sidebarRight toggle          # as before
qs ipc call sidebarRight openTab focus   # tasks | agenda | focus | commits | sea
qs ipc call sidebarRight open            # or: close
```

The sidebar opens on the monitor you are focused on. Set `SIDEBAR_SCREEN=HDMI-A-1`
to pin it to one output, and `SIDEBAR_STILL=1` to freeze the art on a single frame
(saves battery).

### Running it

Needs Quickshell, plus:

- Fonts: Geist, Geist Mono, Symbols Nerd Font, Weather Icons
- `cava`, for the spectrum
- `gh`, logged in, for the Commits tab
- `playerctl`, for playing search results in Spotify
- `python3` and the khal libraries (as before), for the calendar
- `scripts/taskUtil`: build it once with `make -C scripts/taskUtil`

Quickshell must run on Wayland. If your session exports `QT_QPA_PLATFORM=xcb`
(common on NVIDIA setups), start it with `QT_QPA_PLATFORM=wayland`. Otherwise
the sidebar opens as an ordinary centred window instead of docking to the edge.

To try it next to `main` without switching branches, use a worktree:

```sh
git worktree add ../quickshell-rework prototype/sidebar-rework
make -C ../quickshell-rework/scripts/taskUtil
QT_QPA_PLATFORM=wayland qs -p ../quickshell-rework
QT_QPA_PLATFORM=wayland qs ipc -p ../quickshell-rework call sidebarRight toggle
```

### Spotify search

Results inside the card need a (free) Spotify developer app. Spotify does not
allow searching the catalogue without one. You don't log in with it; it only
identifies the sidebar to Spotify:

1. Open https://developer.spotify.com/dashboard, *Create app*. Any name, any
   redirect URI (e.g. `http://127.0.0.1:8888/callback`), tick *Web API*.
2. Copy its *Client ID* and *Client secret* into `~/.config/sidebar/spotify.json`:

   ```json
   {"client_id": "…", "client_secret": "…"}
   ```

   then `chmod 600 ~/.config/sidebar/spotify.json`. The sidebar picks it up
   immediately, without a restart.

Without it, the search page still works: Enter opens your search in the Spotify app.

### Cost

The art only animates while you can see it. With the sidebar closed it uses no
CPU, and `cava` isn't running. With it open, each pair of fish costs up to a
quarter of one core while it is on screen (on the Tasks tab, and behind the clock
if you turn them on). The murmuration, on its own tab, costs about half of one,
and the masthead fish pause while it runs. The resonance ring
is cheap, and only runs while the task list is empty and on screen.

### Layout

```
shell.qml                     windows + IPC (countdown and linuxLogo unchanged)
sidebarRight/
  Theme.qml                   colours, type, motion (singleton)
  Sidebar.qml                 masthead + player + tabs, keyboard routing
  Settings.qml                remembered preferences (fish on/off), in Quickshell's state dir
  components/                 Panel, Mono, Sans, Icon, Rule, TickButton, Segmented,
                              StippleSlider, DotMeter, ScrambleText
  modules/                    Masthead, NowPlaying, TasksPage, AgendaPage,
                              FocusPage, CommitsPage, SeaPage, SpotifySearch
  art/                        SpaceFish, Murmuration, Resonance and their engines (Chaldea, 0BSD)
scripts/
  githubUtil/github_util.py   GitHub activity via gh, cached in ~/.cache/sidebar
  spotifyUtil/spotify_search.py   Spotify catalogue search (client credentials)
  cava/sidebar.conf           raw cava output for the spectrum
  calendarUtil, taskUtil, weatherUtil   as before
```

### Credits

*Fish in space*, *Fish murmuration* and the *Resonance sculpture* are adapted from
[Chaldea](https://github.com/Aleph1-9012/Chaldea) (commit `21d4138`) under 0BSD;
see `sidebarRight/art/LICENSE-chaldea`. The fish-in-space drawing was reworked to
cache the spine and draw into reusable buffers, about three times faster. The
murmuration thins its stippled echoes and paints the grain once.
The resonance sculpture listens to the real music (bass and treble from `cava`)
in place of the original's silent demo beat.
The Stipple Blade slider and the player's halftone idea are after Chaldea too.

---

The original sidebar, on `main`:

![demo](https://raw.githubusercontent.com/2005Andrei/quickshell-sidebar/refs/heads/main/screenshot.png)

![demo](https://raw.githubusercontent.com/2005Andrei/quickshell-sidebar/refs/heads/main/screenshot-2.png)
