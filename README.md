# photo-upscale

A skill for AI agents (Claude Code, Codex, Cursor…) that **enlarges and sharpens photos with AI, 100% on your own computer**.

Tell your agent « agrandis cette photo », « rends ce dossier plus net » or "upscale this photo": it makes the image 2, 3 or 4 times bigger and sharper.

## Why it is different

- **Nothing to install by hand**: no app, no account, no website, nothing to pay, no limit per image.
- **Your photos stay private**: everything runs locally. Your photos, and anything visible in them (faces, documents, screens with emails or passwords, addresses), never leave your computer and are never seen by a third party.
- **Safe downloads**: on the first run the agent fetches the open-source Upscayl engine (under 10 MB) and its AI model (33 MB, or 2.5 MB in fast mode) once, from their official GitHub pages, and checks each file against a fixed SHA-256 fingerprint before using it.
- **Never touches the original**: results go to an `upscaled/` folder next to the photo.

Works on macOS and Linux (script), and on Windows (guided PowerShell steps in `SKILL.md`).

## Install

Copy this folder into your agent's skills folder, for example `~/.agents/skills/photo-upscale/` (or `~/.claude/skills/photo-upscale/`), then ask your agent to upscale a photo.

Or run it directly:

```bash
bash scripts/upscale.sh [--fast] [--scale 2|3|4] [--format jpg|png|webp] <photo or folder> [output folder]
```

## Credits

- Engine: [Upscayl NCNN](https://github.com/upscayl/upscayl-ncnn) (AGPL-3.0) and models from [Upscayl](https://github.com/upscayl/upscayl), based on [Real-ESRGAN](https://github.com/xinntao/Real-ESRGAN) by Xintao Wang. They are downloaded from their official pages, not redistributed here.
- Skill by Maison Akasha (https://maisonakashayoga.fr), made during the « Bras Droit IA » training by Melvynx. MIT license for the skill itself.
