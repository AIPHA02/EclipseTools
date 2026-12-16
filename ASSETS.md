# Assets and their licences

The source code is under the [MIT licence](LICENSE). Not everything in `assets/` is code, so the files are listed here with their terms.

| File | What it is | Terms |
|---|---|---|
| `assets/sounds/*.wav` | The heads-up, tick, hatch and honey sounds, synthesised for this project. | MIT |
| `assets/drawing.png`, `assets/hero.png`, `assets/background.jpg` | The author's pencil fan drawing, the part of it used in the top card, and the launcher picture built from it by `tools/make_background.py` (the rows are drawn there). The drawing shows a character from *Yu-Gi-Oh!*, which belongs to its rights holders. | **Not MIT.** The drawing is supplied by the project author; the character belongs to its rights holders. Forks should replace it with their own picture. |
| `assets/icon.ico` | The program icon (a white disc with a flat black 3x3 grid and a small ring in the middle, on a red square), drawn by `tools/make_icon.py`. | MIT |
| `docs/images/*.png` | Screenshots for the README. Some show PokeMMO's interface. | The program's own windows: MIT. Game graphics belong to their owners. |

PokeMMO and the names of Pokémon belong to their owners. This project is not affiliated with or endorsed by PokeMMO, Nintendo, Game Freak or Konami.

The files in `src/embedded/` are base64 copies of the assets and have the same terms. To change the launcher picture or the icon, edit `assets/hero.png` (880x496), `tools/make_background.py` or `tools/make_icon.py`, run them, then `python tools/embed_assets.py`. To build without the drawing, replace `assets/hero.png` with your own 880x496 picture.
