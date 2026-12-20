# Assets and their licences

The source code and everything in `assets/` are under the [MIT licence](LICENSE). Only the README screenshots, which are not part of the program, can show other people's work.

| File | What it is | Terms |
|---|---|---|
| `assets/sounds/*.wav` | The heads-up, tick, hatch and honey sounds, synthesised for this project. | MIT |
| `assets/hero.png`, `assets/background.jpg` | The launcher picture (an original aurora with a luminous ring, echoing the icon), drawn from scratch by `tools/make_hero.py`, and the full launcher card built from it by `tools/make_background.py` (the rows are drawn there). | MIT |
| `assets/icon.ico` | The program icon (a white disc with a flat 4x4 grid and a small ring in the middle, on a blue square), drawn by `tools/make_icon.py`. | MIT |
| `store/screenshots/*.png` | Screenshots of the program's own windows for the Store listing, on a plain background (no game graphics). | MIT |
| `store/Images/*.png` | The program icon in the sizes the Microsoft Store version needs, scaled from `assets/icon.ico`. | MIT |
| `docs/images/*.png` | Screenshots for the README. Some show PokeMMO's interface. | The program's own windows: MIT. Game graphics belong to their owners. |

PokeMMO and the names of Pokémon belong to their owners. This project is not affiliated with or endorsed by PokeMMO, Nintendo, Game Freak or Konami.

The files in `src/embedded/` are base64 copies of the assets and have the same terms. To change the launcher picture or the icon, edit `tools/make_hero.py`, `tools/make_background.py` or `tools/make_icon.py` (or replace `assets/hero.png` with your own 880x496 picture), run them, then `python tools/embed_assets.py`.
