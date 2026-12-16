# Assets and their licences

The source code and every file in `assets/` are under the [MIT licence](LICENSE).

| File | What it is | Terms |
|---|---|---|
| `assets/sounds/*.wav` | The heads-up, tick, hatch and honey sounds, synthesised for this project. | MIT |
| `assets/background.jpg` | The launcher picture (the three tool icons and the rows), drawn by `tools/make_background.py`. | MIT |
| `assets/icon.ico` | The program icon (the grid symbol on a blue square), drawn by `tools/make_icon.py`. | MIT |
| `docs/images/*.png` | Screenshots for the README. Some show PokeMMO's interface. | The program's own windows: MIT. Game graphics belong to their owners. |

**No video comes with the program.** The Subway Surfers row plays a video file that the user picks in a file dialog; it stays on the user's computer.

PokeMMO and the names of Pokémon belong to their owners. This project is not affiliated with or endorsed by PokeMMO, Nintendo, Game Freak or SYBO Games.

The files in `src/embedded/` are base64 copies of the assets and have the same terms. To change the launcher picture or the icon, edit `tools/make_background.py` or `tools/make_icon.py`, run them, then `python tools/embed_assets.py`.
