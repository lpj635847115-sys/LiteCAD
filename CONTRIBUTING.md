# Contributing to LiteCAD

Thank you for your interest in contributing to **LiteCAD**! Whether you are reporting a bug, suggesting a practical CAD workflow improvement, or submitting a new AutoLISP command, your help is always welcome.

---

## Design Principles

Before adding features, please keep LiteCAD's core philosophy in mind:

1. **Lightweight & Cross-Discipline**: Prioritize high-frequency pain points useful across general CAD drafting rather than bloated discipline-specific block libraries.
2. **100% Plaintext Source**: Only commit readable `.lsp`, `.dcl`, `.ps1`, and Markdown files. Do **not** submit compiled `.vlx`, `.fas`, `.dll`, or `.exe` binaries.
3. **Cross-Platform Compatibility**: Ensure your code relies on standard AutoLISP / Visual LISP (`vl-*`, `vla-*`, `vlax-*`) APIs that work cleanly across **AutoCAD (2008–2026)**, **ZWCAD**, and **GstarCAD**. Avoid Express Tools dependencies.
4. **Zero Shortcut Pollution**: All standard commands must use the `c:LC*` prefix so they never overwrite native CAD aliases.

---

## Coding Standards

- **Session & Error Guard**: Every interactive `c:LC*` command must declare a local `*error*` function and wrap its body with `(lc:begin-session ...)` and `(lc:end-session)` so `UNDO` marks and system variables (`CMDECHO`, `OSMODE`, `FILEDIA`, etc.) are always restored on `ESC` cancellation.
- **Local Variable Hygiene**: Declare all temporary variables after `/` in `(defun name (args / local1 local2) ...)` to avoid leaking globals.
- **No Unclosed Dialog Interactions**: In DCL callbacks (`action_tile`), never invoke interactive CAD selection functions (`ssget`, `entsel`, `getpoint`) before `(done_dialog)` and `(unload_dialog)` finish.
- **File Encoding**: Keep all repository source files in **UTF-8 (no BOM)**. Legacy ANSI/GBK compatibility is handled automatically at build time by `scripts/build_bundle.ps1 -IncludeGbk`.

---

## Checklist for Adding a New Command

1. **Implement the command** in the appropriate module under `src/` (or create a new `src/<module>.lsp` file).
2. **Register new modules** (if you added a new `.lsp` file) in both:
   - `LiteCAD.lsp` (`lc:load-modules`)
   - `scripts/build_bundle.ps1` (`$moduleFiles`)
3. **Expose in UI & Help**:
   - Add a button entry (`key = "cmd_LCXXXX"`) in `ui/litecad.dcl`
   - Bind `("cmd_LCXXXX" . c:LCXXXX)` in `LiteCAD.lsp` and `scripts/build_bundle.ps1`
   - Update `c:LCHELP` in `LiteCAD.lsp`
4. **Update Documentation**:
   - Document the command in both `README.md` (Chinese) and `README_EN.md` (English).
5. **Run Static Verification**:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\scripts\build_bundle.ps1 -IncludeGbk
   powershell -ExecutionPolicy Bypass -File .\tests\verify_lisp.ps1
   ```
   All checks (LISP parenthesis balance, DCL brace balance, duplicate command detection, module coverage, panel bindings, and standalone bundle syntax) must report **`[PASS]`** before opening a Pull Request.

---

## Reporting Issues

When opening an issue, please include:
- CAD software name and version (e.g., AutoCAD 2024, ZWCAD 2025, GstarCAD 2024)
- Operating system and LiteCAD version
- Exact command name and steps to reproduce (or a minimal sample drawing description)
- Any error messages shown on the CAD command line
