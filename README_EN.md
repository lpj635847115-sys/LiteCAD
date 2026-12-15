# LiteCAD — Lightweight Open-Source CAD Productivity Toolbox

![License](https://img.shields.io/badge/License-MIT-green.svg)
![Language](https://img.shields.io/badge/Language-AutoLISP%20%2F%20DCL-blue.svg)
![Platform](https://img.shields.io/badge/CAD-AutoCAD%20%7C%20ZWCAD%20%7C%20GstarCAD-orange.svg)
![ZeroBinary](https://img.shields.io/badge/Security-100%25%20Plaintext%20Source-brightgreen.svg)

**[简体中文](./README.md) | English | [日本語](./docs/README_JA.md) | [한국어](./docs/README_KO.md) | [Español](./docs/README_ES.md) | [Deutsch](./docs/README_DE.md) | [Русский](./docs/README_RU.md)**

**LiteCAD** is a lightweight, 100% plaintext open-source AutoLISP/DCL productivity toolbox for **AutoCAD**, **ZWCAD**, and **GstarCAD** — engineered around simplicity, zero installation, zero compiled binaries, and zero shortcut conflicts.

---

## Why LiteCAD?

Large all-in-one CAD plugin suites are powerful, yet engineers working across disciplines frequently face three drawbacks:
1. **Bloated Command Surface**: Hundreds of files and 300+ discipline-specific commands create steep memorization overhead and often hijack native CAD shortcuts.
2. **Closed-Source Binaries**: Core logic is frequently locked inside `.vlx`, `.dll`, or `.exe` installers — impossible to inspect or customize, and prone to antivirus false positives.
3. **Painful Cross-Platform Setup**: Heavy installers tied to specific AutoCAD versions make migration across machines or alternative DWG platforms (ZWCAD / GstarCAD) cumbersome.

**How LiteCAD Solves This:**
- **Pareto-Focused Toolbox (35 High-Impact Commands)**: Distills the everyday bottlenecks shared across Architecture, Civil, MEP, Structural, Survey, and Mechanical drafting into **6 core modules + 2 onboarding/UX utilities**.
- **Visual Control Panel (`LC`)**: No need to memorize commands — type **`LC`** to open a clean two-column DCL button panel and trigger any tool with a single click.
- **100% Plaintext Source Code**: Only readable `.lsp` and `.dcl` files. Zero `.exe`, `.dll`, or `.vlx` binaries — never triggers antivirus warnings and trivial to audit or fork.
- **Undo-Safe & OSNAP-Safe Kernel**: Every command runs inside a guarded `UNDO` mark with a local `*error*` handler. Pressing `ESC` mid-command always restores `OSMODE` and other system variables cleanly, and every operation reverts in a single `Ctrl+Z`.

> **Note on UI Language**: Command names (`LC`, `LCZ`, `LCSTAT`, etc.) are universal ASCII identifiers and work identically in all language editions of AutoCAD, ZWCAD, and GstarCAD. Interactive command-line prompts and DCL button labels are currently displayed in Simplified Chinese; international users can refer directly to the English command reference below.

---

## 30-Second Quick Start

### Option 1: Drag-and-Drop (Recommended)
1. Download or clone this repository to a local folder (e.g., `D:\LiteCAD`).
2. Open **AutoCAD (2008–2026)**, **ZWCAD**, or **GstarCAD**.
3. Drag **`LiteCAD.lsp`** directly into the CAD drawing viewport (on the very first drag-and-drop outside support paths, a file picker prompts once to locate `LiteCAD.lsp` and permanently remembers the directory).
4. Type **`LC`** and press `Enter` to open the visual toolbox panel.
5. **Instant Sandbox Demo**: Open any blank drawing and run **`LCDEMO`** — it generates a 6-zone test drawing in 1 second so you can try out every major command immediately.

### Option 2: Auto-Load on Startup
1. Run `APPLOAD` in CAD.
2. Under **Startup Suite**, click **Contents...** → **Add...**.
3. Select `LiteCAD.lsp` and close. LiteCAD will load automatically with every drawing.

### Option 3: Build a Single-File Portable Bundle (Optional)
To bundle all modules and the embedded DCL panel into a standalone single `.lsp` file (plus an optional `ANSI/GBK` build for legacy AutoCAD 2008–2020), run in PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\build_bundle.ps1 -IncludeGbk
```

The standalone bundles are written to `dist/` and can be dragged onto any machine without accompanying subfolders. Pre-built bundles are also attached to [GitHub Releases](../../releases).

---

## Complete Command Reference

> Tip: Type **`LC`** to launch the visual panel, or **`LCHELP`** to print the full cheat sheet in the CAD text window.

### 1. Layer Control & Drawing Cleanup (`src/layer_clean.lsp`)
| Command | Feature | What It Solves |
| :--- | :--- | :--- |
| **`LCZ`** | Flatten to `Z=0` | Resets non-zero elevations and Z-coordinates across selected or all entities, fixing broken `FILLET`, `TRIM`, and skewed distance snaps |
| **`LCPURGE`** | Deep Drawing Cleanup | Removes zero-length segments and blank text, purges unused definitions, and strips bloated `RegApps` that cause multi-second copy/paste freezes |
| **`LCLOFF`** | Pick-to-Hide Layer | Continuously click entities to turn off their layers while automatically guarding the current active layer |
| **`LCLISO`** | Isolate Selected Layers | Keeps only the layers of selected entities visible and hides all other clutter layers |
| **`LCLON`** | Unisolate / Thaw All | Turns on and thaws every layer in the drawing in one step |
| **`LCLMRG`** | Pick-to-Merge Layers | Pick a source-layer entity and a target-layer entity to migrate all source objects onto the target layer and purge the empty layer |
| **`LCLCUR`** | Pick-to-Set Current Layer | Click any entity to make its layer current (auto-thaws and turns on the target layer, repeatable) so you never dig through the layer dropdown |

### 2. Text Formatting, Numbering & Batch Editing (`src/text_num.lsp`)
| Command | Feature | What It Solves |
| :--- | :--- | :--- |
| **`LCNUM`** | Smart Incremental Numbering | Auto-detects prefix/suffix and preserves leading zeros (e.g., `J-01 → J-02 → ... → J-10`); supports replacing existing text or placing new labels |
| **`LCSUM`** | Sum Numbers in Text | Extracts numeric values from mixed labels (e.g., `S=128.5m2`), reports count/sum/avg/min/max, and optionally writes the total to the drawing |
| **`LCCALC`** | Batch Text Arithmetic | Applies `+ / - / * / /` constants to numeric or elevation labels (e.g., shifting all `EL +3.600m` by `+0.300`) while preserving prefixes, suffixes, decimals, and explicit `+` signs |
| **`LCALIGN`** | Text Alignment & Spacing | Aligns scattered `TEXT`/`MTEXT` entities Left, Center, or Right by exact bounding box, or distributes them vertically at uniform row spacing |
| **`LCAFFIX`** | Batch Prefix & Suffix | Prepends a prefix and/or appends a suffix across selected `TEXT` and `MTEXT` objects |
| **`LCTCOPY`** | Text Content Painter | Copies text content from a source text/attribute onto multiple target texts while preserving each target's exact position, height, rotation, and layer |
| **`LCTJOIN`** | Merge Fragmented Text | Joins broken `TEXT`/`MTEXT` fragments (common in PDF-to-DWG imports) in natural reading order (top-to-bottom, left-to-right) |
| **`LCFIND`** | Scoped Find & Replace | Fast single-pass find-and-replace across selected (or all) `TEXT`, `MTEXT`, and block attributes — immune to infinite replacement loops |
| **`LCTHT`** | Unify Text Height | Select `TEXT`/`MTEXT` and set them all to one height in a single step (defaults to the first object's height) |

### 3. Quantity Takeoff & Bidirectional Excel/CSV Exchange (`src/stat_table.lsp`)
| Command | Feature | What It Solves |
| :--- | :--- | :--- |
| **`LCSTAT`** | Comprehensive Quantity Summary | Groups selected entities by layer and type/block name to tally counts, true curve lengths (including arcs/splines), and closed areas; outputs a CAD table and/or Excel `.csv` |
| **`LCT2CSV`** | Line-and-Text Table to Excel | Reconstructs "fake CAD tables" built from loose lines and text using adaptive Y-row and X-column clustering, exporting clean Excel-ready `.csv` |
| **`LCCSV2T`** | CSV to Native CAD Table | Reads a local `.csv` file (with automatic UTF-8 BOM stripping and quoted-field parsing) and draws an editable, auto-sized native vector table in CAD |
| **`LCCRD`** | Batch Vertex Coordinate Export | Extracts polyline vertices or points, places `P1, P2...` callouts, and exports coordinate tables in either CAD `(X, Y)` or Survey `(N=Y, E=X)` convention |
| **`LCIMPCRD`** | Import CSV Coordinates & Plot | Reads `.csv`/`.txt` coordinate lists to plot points, place labels, optionally connect open/closed polylines, and auto-zoom to the plotted area |

### 4. Drafting & Dimension Enhancements (`src/draw_dim.lsp`)
| Command | Feature | What It Solves |
| :--- | :--- | :--- |
| **`LCAREA`** | Label Area & Perimeter | Places centered area (`S`) and perimeter (`L`) annotations inside closed polylines, circles, or hatches with `mm → m²/m` or `1:1` unit conversion |
| **`LCCEN`** | Auto Centerlines | Automatically loads the `CENTER` linetype and draws proportional red cross-centerlines over selected circles, arcs, ellipses, or rectangles |
| **`LCDIMALIGN`** | Align Dimensions | Aligns uneven horizontal, vertical, or angled linear/aligned dimensions onto a single user-picked reference line via normal projection |
| **`LCBOX`** | Minimum Bounding Box | Draws a closed outer bounding rectangle around any complex selection with optional outward offset distance and reports total width × height |

### 5. Title Block Indexing, Batch Splitting & Attribute Editing (`src/sheet_catalog.lsp`)
| Command | Feature | What It Solves |
| :--- | :--- | :--- |
| **`LCCAT`** | Auto Drawing Sheet Index | Sorts multiple model-space title blocks (top-to-bottom, left-to-right), extracts sheet number/title/scale from block attributes or bottom-right title-block text, and generates a CAD index table + `.csv` |
| **`LCSPLIT`** | Batch Split Frames to DWGs | Automatically splits multiple model-space sheets into individual `<Index>_<SheetNo>_<Title>.dwg` files via `-WBLOCK` + `OOPS`, keeping the original drawing intact |
| **`LCBATCHATTR`** | Batch Edit Block Attributes | Synchronizes a matching attribute tag (e.g., `DATE`, `REV`, `PROJECT`) across dozens of title block references at once |

### 6. Block Maintenance & Pre-Takeoff Topology Repair (`src/block_topo.lsp`)
| Command | Feature | What It Solves |
| :--- | :--- | :--- |
| **`LCBLKBASE`** | In-Place Block Basepoint Editor | Relocates a block's basepoint and mathematically compensates every reference across all layouts (handling rotation, non-uniform scaling, mirroring, and attributes) with **zero visual displacement** |
| **`LCBLKREP`** | Batch In-Place Block Replace | Replaces selected block references with a target block while preserving insertion point, scale, rotation, layer, and matching attribute values |
| **`LCJ`** | One-Step Polyline Join | Joins touching lines, arcs, and polylines with configurable fuzz tolerance (`PEDITACCEPT=1`), skipping repetitive native `PEDIT` prompts |
| **`LCOVER`** | Duplicate Line & Text Remover | Pure-LISP `O(N log N)` duplicate detector (no Express Tools required) that removes overlapping forward/reverse lines, circles, arcs, and duplicate text |
| **`LCGAP`** | Boundary Gap Detector | Identifies open hanging endpoints on boundary curves and places high-visibility target markers on layer `LC_GAP_MARK` to pinpoint `HATCH` leaks (includes one-click marker cleanup) |

### Onboarding & Shortcut Customization (`src/ux_tools.lsp`)
| Command | Feature | What It Solves |
| :--- | :--- | :--- |
| **`LCDEMO`** | Generate Test Sandbox Drawing | Builds a 6-zone interactive test drawing containing Z≠0 lines, duplicates, gapped loops, elevation/fragmented text, a fake table, eccentric blocks, uneven dimensions, and sample title blocks |
| **`LCALIAS`** | Optional 2-Letter Alias Switch | Toggles 12 conflict-free 2-letter aliases (`ZZ→LCZ`, `QQ→LCPURGE`, `GG→LCLOFF`, `II→LCLISO`, `KK→LCLON`, `NN→LCNUM`, `QH→LCSUM`, `BG→LCT2CSV`, `TJ→LCSTAT`, `MJ→LCAREA`, `LJ→LCJ`, `CF→LCSPLIT`) with persistent preference memory |

---

## Repository Structure

```text
LiteCAD/
├── LiteCAD.lsp              # Main loader entry (drag into CAD; hosts LC panel & LCHELP)
├── ui/
│   └── litecad.dcl          # Visual control panel dialog definition
├── src/
│   ├── core.lsp             # Shared kernel (UNDO guard, error recovery, number/CSV parser, table drawer)
│   ├── layer_clean.lsp      # Module 1: Layer control & drawing cleanup
│   ├── text_num.lsp         # Module 2: Text formatting, numbering & batch editing
│   ├── stat_table.lsp       # Module 3: Quantity takeoff & bidirectional CSV/Excel exchange
│   ├── draw_dim.lsp         # Module 4: Drafting & dimension enhancements
│   ├── sheet_catalog.lsp    # Module 5: Sheet indexing, batch splitting & attribute sync
│   ├── block_topo.lsp       # Module 6: Block maintenance & topology repair
│   └── ux_tools.lsp         # UX tools: Interactive demo generator & optional alias toggle
├── scripts/
│   └── build_bundle.ps1     # Builds standalone single-file UTF-8 & legacy ANSI/GBK bundles
├── tests/
│   └── verify_lisp.ps1      # Static lexer (parenthesis/brace balance, module coverage, UI binding checks)
├── docs/
│   ├── README_JA.md         # Japanese documentation (日本語)
│   ├── README_KO.md         # Korean documentation (한국어)
│   ├── README_ES.md         # Spanish documentation (Español)
│   ├── README_DE.md         # German documentation (Deutsch)
│   └── README_RU.md         # Russian documentation (Русский)
├── README.md                # Simplified Chinese documentation
├── README_EN.md             # English documentation (this file)
├── CONTRIBUTING.md          # Contribution & development guidelines
├── .gitignore               # Ignores CAD backups, lock files, build artifacts, and secrets
└── LICENSE                  # MIT License
```

---

## Development & Verification

Adding a new command follows a clean, safe boilerplate (~10 lines):

```lisp
(defun c:LCMYCMD ( / *error* ss)
  (defun *error* (msg) (lc:handle-error msg))
  (lc:begin-session '("CMDECHO" "OSMODE"))
  ;; Your implementation here...
  (lc:end-session)
)
```

Before submitting a Pull Request, run the built-in static verification suite to check parenthesis/brace balance, duplicate command names, module loader coverage, and DCL button bindings:

```powershell
powershell -ExecutionPolicy Bypass -File .\tests\verify_lisp.ps1
```

See [CONTRIBUTING.md](./CONTRIBUTING.md) for detailed contribution guidelines.

---

## License

Released under the [MIT License](./LICENSE). Feel free to use, customize, and contribute!
