# photo-upscale

A skill for AI agents (Claude Code, Codex, Cursor…) that **enlarges and sharpens photos with AI, 100% on your own computer**.

Tell your agent "upscale this photo" or "make this folder sharper" (in any language): it makes the image 2, 3 or 4 times bigger and sharper.

## Why it is different

- **Nothing to install by hand**: no app, no account, no website, nothing to pay, no limit per image.
- **Your photos stay private**: everything runs locally. Your photos, and anything visible in them (faces, documents, screens with emails or passwords, addresses), never leave your computer and are never seen by a third party.
- **Safe downloads**: on the first run the agent fetches the open-source Upscayl engine (under 10 MB) and its AI model (33 MB, or 2.5 MB in fast mode) once, from their official GitHub pages, and checks each file against a fixed SHA-256 fingerprint before using it.
- **Never touches the original**: results go to an `upscaled/` folder next to the photo.

Works on macOS, Linux and Windows. When the computer has several graphics chips, it uses the most powerful one; on a dedicated GPU or Apple silicon, single photos also get the extra-accurate TTA mode.

## Install

Copy this folder into your agent's skills folder, for example `~/.agents/skills/photo-upscale/` (or `~/.claude/skills/photo-upscale/`; on Windows `%USERPROFILE%\.agents\skills\photo-upscale\`), then ask your agent to upscale a photo.

Or run it directly.

### macOS and Linux

```bash
bash scripts/upscale.sh [--fast] [--model standard|high-fidelity|lite] [--tta|--no-tta] [--gpu N] [--scale 2|3|4] [--format jpg|png|webp] <photo or folder> [output folder]
```

Needs `curl` and `unzip` (present on macOS and most Linux systems) and a graphics chip with Vulkan (macOS: every Mac, through MoltenVK built into the engine; Linux: your GPU's Vulkan driver).

### Windows

```powershell
powershell -ExecutionPolicy Bypass -File scripts\upscale.ps1 [-Fast] [-Model standard|high-fidelity|lite] [-Tta|-NoTta] [-Gpu N] [-Scale 2|3|4] [-Format jpg|png|webp] <photo or folder> [output folder]
```

Works in Windows PowerShell 5.1 and PowerShell 7, no admin rights. The engine goes into `%LOCALAPPDATA%\photo-upscale`.

## Credits

- Engine: [Upscayl NCNN](https://github.com/upscayl/upscayl-ncnn) (AGPL-3.0) and models from [Upscayl](https://github.com/upscayl/upscayl), based on [Real-ESRGAN](https://github.com/xinntao/Real-ESRGAN) by Xintao Wang. They are downloaded from their official pages, not redistributed here.
- Skill by Maison Akasha (https://maisonakashayoga.fr), made during the "Bras Droit IA" training by Melvynx. MIT license for the skill itself.
