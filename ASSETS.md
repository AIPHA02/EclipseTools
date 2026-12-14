# Assets and their licences

The source code is under the [MIT licence](LICENSE). Not everything in `assets/` is code, so the files are listed here with their terms.

| File | What it is | Terms |
|---|---|---|
| `assets/sounds/*.wav` | The heads-up, tick, hatch and honey sounds, synthesised for this project. | MIT, same as the code. |
| `assets/drawing.png`, `assets/background.jpg` | The pencil drawing used for the launcher picture, and the picture built from it by `tools/make_background.py`. It shows a character from *Yu-Gi-Oh!*, which belongs to its rights holders. | **Not MIT.** The drawing is supplied by the project author and all rights stay with the artist. Forks should replace it with their own picture. |
| `assets/icon.ico` | The program icon, supplied by the project author. | **Not MIT.** All rights reserved by the author. Forks should replace it. |
| `assets/subway.mp4` | A short muted gameplay recording of *Subway Surfers*, recorded by the author. The game's graphics belong to its publisher. | **Not MIT.** It may be removed on request. You can play your own video by putting a file named `subway.mp4` next to the exe. |

PokeMMO and the names of Pokémon belong to their owners. This project is not affiliated with or endorsed by PokeMMO, Nintendo, Game Freak, Konami or SYBO Games.

To build without the non-MIT files, delete them, run `python tools/embed_assets.py` and build as usual. The program works without them: the launcher gets a plain dark picture, the Subway button reports that no video is built in, and the exe gets the default icon.
