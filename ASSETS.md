# Assets and their licences

The source code is under the [MIT licence](LICENSE). Not everything in `assets/` is code, so the files are listed here with their terms.

| File | What it is | Terms |
|---|---|---|
| `assets/sounds/*.wav` | The heads-up, tick, hatch and honey sounds, synthesised for this project. | MIT, same as the code. |
| `assets/drawing.png`, `assets/background.jpg` | A pencil fan drawing used for the launcher picture, and the launcher picture built from it. It shows a character from *Yu-Gi-Oh!*, which belongs to its rights holders. | **Not MIT.** The drawing is supplied by the project author; the character belongs to its rights holders. Forks should replace it with their own picture. |
| `assets/icon.ico` | The program icon, uploaded by the project author. It appears to be official *Yu-Gi-Oh!* artwork. | **Not MIT and not owned by the author.** The artwork belongs to its rights holders (Konami / Studio Dice). It should be replaced with an original icon. |
| `docs/images/*.png` | Screenshots for the README. Some show PokeMMO's interface. | The program's own windows: MIT. Game graphics belong to their owners. |
| `assets/subway.mp4` | A short muted gameplay recording of *Subway Surfers*, recorded by the author. The game's graphics belong to its publisher. | **Not MIT.** It may be removed on request. You can play your own video by putting a file named `subway.mp4` next to the exe. |

PokeMMO and the names of Pokémon belong to their owners. This project is not affiliated with or endorsed by PokeMMO, Nintendo, Game Freak, Konami or SYBO Games.

The files in `src/embedded/` are base64 copies of these assets and have the same terms as the originals.

To build `PokemmoTools.exe` without the non-MIT files, delete them, remove the `;@Ahk2Exe-SetMainIcon` line from `PokemmoTools.ahk`, run `python tools/embed_assets.py` and build as usual. The program works without them: the launcher gets a plain dark picture, the Subway Surfers row reports that no video is built in (your own `subway.mp4` next to the exe still plays), and the exe gets the default icon.
