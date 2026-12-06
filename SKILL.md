---
name: photo-upscale
description: Enlarge and sharpen photos with AI, 100% on the user's own computer - no app to install, no account, no website, nothing paid, the photos never leave the machine. Uses the open-source Upscayl engine (Real-ESRGAN), fetched once and checked automatically. Use when the user asks to upscale a photo, make an image bigger or sharper, improve a blurry or low-res picture, prepare a photo for print, a website or social media, or batch-enlarge a whole folder ("agrandis cette photo", "rends cette image plus nette", "améliore la qualité de mes photos").
allowed-tools: Bash
---

Make the user's photos bigger and sharper, entirely offline after the first run. Talk to the user in their language, short, no jargon (say "le moteur" or "l'outil", never "binary", "ncnn" or "Vulkan").

## Why it is local (say it to the user once, in one or two lines)

Everything runs on their own computer: no app to download, no account to create, no website to upload photos to. Their photos, and anything visible in them (faces, documents, screens with emails or passwords, addresses), never leave the machine and are never seen by a third party. It is also free, with no limit per image. The only download is the open-source engine and its AI model, once, from their official GitHub pages, checked against fixed fingerprints (SHA-256) before use.

## How

Run the script that sits next to this file.

macOS and Linux:

```bash
bash <this skill folder>/scripts/upscale.sh [--fast] [--model standard|high-fidelity|lite] [--tta|--no-tta] [--gpu N] [--scale 2|3|4] [--format jpg|png|webp] <photo or folder> [output folder]
```

Windows (PowerShell, same options with a dash and a capital: `-Fast`, `-Model`, `-Tta`, `-NoTta`, `-Gpu`, `-Scale`, `-Format`):

```powershell
powershell -ExecutionPolicy Bypass -File <this skill folder>\scripts\upscale.ps1 [-Fast] [-Scale 2] [-Format jpg] <photo or folder> [output folder]
```

- Default: x4, model `upscayl-standard-4x` (best for real photos), same format as the original.
- `--fast`: lighter model (`upscayl-lite-4x`), several times quicker, a bit less detail: use it for big batches or a quick preview.
- `--model high-fidelity`: another full-size model, sometimes more natural on skin and textures; offer it when the user is not happy with the standard result.
- `--scale 2` when the user just wants it a bit bigger (x4 on a big photo makes a huge file).
- **Graphics chip, chosen by itself**: on the first run the script lists the graphics chips. With several (for example an Intel chip plus an NVIDIA or AMD card), it uses the most powerful one explicitly and says which. `--gpu N` forces one.
- **Strong machines**: with a dedicated GPU or Apple silicon, a single photo also gets the extra-accurate TTA mode (about 6 to 8 times more work, a little finer detail). `--no-tta` skips it, `--tta` forces it elsewhere (slow on a laptop chip: on a 2018 Intel MacBook Pro a 300x200 photo took 16 s without it, 103 s with it). Folders never get TTA unless asked.
- Output goes to an `upscaled/` folder next to the photo (or inside the folder given), named `<name>-x4.<ext>`. **Nothing is ever overwritten**: a second run gives `<name>-x4-2.<ext>`, and a folder whose `upscaled/` already holds results goes to `upscaled-2/`. The original is never touched and nothing is deleted. For a whole folder the engine writes PNG unless you pass `--format jpg` (lighter files, best for the web and social media).
- First run: say it downloads the engine (about 4 to 10 MB) and the model (about 33 MB, 2.5 MB with `--fast`) once, into `~/.local/share/photo-upscale/` (Windows: `%LOCALAPPDATA%\photo-upscale`). If a fingerprint does not match, the script refuses the file: tell the user and stop, never bypass it.
- Time: from a few seconds to about a minute per photo, depending on the computer and the size. For a folder, tell the user roughly how long before starting, and run it in the background.

Then check the result: give the new size (`sips -g pixelWidth -g pixelHeight` on macOS, `identify` or `file` on Linux, `(Get-Item <file>)` plus an image viewer on Windows) and show or open the image so the user can compare. If a photo is already very large (over about 4000 px), suggest `--scale 2` first.

## Fixed fingerprints (SHA-256)

- Engine `20251207-174704`: macOS zip `277419791281a56eae0c739c70120b974d7267cf7c2de8e86dc09798d4b314db`, Linux zip `a9fab3c770b62f2b7a35d8d6d61eb4e8b3aef79128b665c919d080b85a2292f2`, Windows zip `1F0F65C5D2ADE866555E2AC467D35952C35A47080A4060FE56A1AB028F67258A`.
- Models from upscayl commit `e1aeaf1217b6061b4212b87c9fd421984f73e437`: `upscayl-standard-4x.bin` 713ee713b0353afaa27976f0563a64a5043bd70b9bd8936c2e26e25ebcdbcddf, `.param` 35330ececcea33b6c397a72548e788d5d53becee4734c50b7fada36e89f10a86; `upscayl-lite-4x.bin` 85ee266b632a765a725425ba6a5620c088c8aa2939a03063b2d83b3462724cc1, `.param` 22174924330297357434ad21ed0af7f4b820008d2a502b492754d130d4142714; `high-fidelity-4x.bin` 8a135402b4f39286121b76abb47601a6b7b7e8d4f3e999a5aaa45ed277824fb4, `.param` 4576ed5c2fc5fa250d3c3d585ef02248f26abdfc1867088078f501fe71e5d61e.

## Limits to tell the user when they matter

- It invents plausible detail: great for photos, textures and faces at normal size, not a way to read a blurred number plate or text that is not there.
- Works on JPG, PNG and WebP. For HEIC (iPhone), convert first (`sips -s format jpeg` on macOS).
- Needs a graphics chip the engine can use (every Mac and most PCs). If it says no GPU is found, there is no slow CPU mode: tell the user plainly and stop.

Credits: Upscayl engine (upscayl/upscayl-ncnn, AGPL-3.0) and models (upscayl/upscayl), based on Real-ESRGAN by Xintao Wang.
