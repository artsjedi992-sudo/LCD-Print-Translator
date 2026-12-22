# LCD Print Translator

A small Windows desktop utility written in Object Pascal (Lazarus / Free Pascal).

## What it does

1. Opens an Arduino `Print.ino` file (also accepts TXT files).
2. Finds complete `lcd.print(...)` expressions that contain Cyrillic text.
3. Shows each identical expression only once.
4. Keeps the original expression visible and read-only.
5. Lets you edit a copy of the complete expression in the second field.
6. Shows live character counts for the original and edited expressions. Spaces count as characters.
7. Saves a translated copy of the source file, replacing every occurrence of each original expression.

The original input file is never overwritten.

## Build locally

Install Lazarus (which includes Free Pascal), open `LCDPrintTranslator.lpi`, and press Run or Build.

## GitHub Actions

Every push to `main` and every manual workflow run compiles a Windows executable. Download the artifact named **LCDPrintTranslator-Windows** from the workflow run's Artifacts section.

## Project files

- `src/LCDPrintTranslator.lpr` — program entry point.
- `src/MainUnit.pas` — application UI and source processing.
- `LCDPrintTranslator.lpi` — Lazarus project.
- `.github/workflows/build.yml` — Windows build workflow.

## Notes

This first version targets standard Arduino calls written as `lcd.print(...)`. The source is saved as a new file with the suffix `_EN`. Review the generated file before compiling or uploading firmware.
