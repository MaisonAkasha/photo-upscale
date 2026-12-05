---
name: photo-upscale
description: Enlarge and sharpen photos with AI, 100% on the user's own computer - no app to install, no account, no website, nothing paid, the photos never leave the machine. Uses the open-source Upscayl engine (Real-ESRGAN), fetched once and checked automatically. Use when the user asks to upscale a photo, make an image bigger or sharper, improve a blurry or low-res picture, prepare a photo for print, a website or social media, or batch-enlarge a whole folder ("agrandis cette photo", "rends cette image plus nette", "améliore la qualité de mes photos").
allowed-tools: Bash
---

Make the user's photos bigger and sharper, entirely offline after the first run. Talk to the user in their language, short, no jargon (say "le moteur" or "l'outil", never "binary", "ncnn" or "Vulkan").

## Why it is local (say it to the user once, in one or two lines)

Everything runs on their own computer: no app to download, no account to create, no website to upload photos to. Their photos, and anything visible in them (faces, documents, screens with emails or passwords, addresses), never leave the machine and are never seen by a third party. It is also free, with no limit per image. The only download is the open-source engine and its AI model, once, from their official GitHub pages, checked against fixed fingerprints (SHA-256) before use.

## How

Run the script that sits next to this file:

```bash
bash <this skill folder>/scripts/upscale.sh [--fast] [--scale 2|3|4] [--format jpg|png|webp] <photo or folder> [output folder]
```

- Default: x4, model `upscayl-standard-4x` (best for real photos), same format as the original.
- `--fast`: lighter model (`upscayl-lite-4x`), several times quicker, a bit less detail: use it for big batches or a quick preview.
- `--scale 2` when the user just wants it a bit bigger (x4 on a big photo makes a huge file).
- Output goes to an `upscaled/` folder next to the photo (or inside the folder given), named `<name>-x4.<ext>`. The original is never overwritten. For a whole folder the engine writes PNG unless you pass `--format jpg` (lighter files, best for the web and social media).
- First run: say it downloads the engine (about 4 to 10 MB) and the model (about 33 MB, 2.5 MB with `--fast`) once, into `~/.local/share/photo-upscale/`. If a fingerprint does not match, the script refuses the file: tell the user and stop, never bypass it.
- Time: from a few seconds to about a minute per photo, depending on the computer and the size. For a folder, tell the user roughly how long before starting, and run it in the background.

Then check the result: give the new size (`sips -g pixelWidth -g pixelHeight` on macOS, `identify` or `file` on Linux) and show or open the image so the user can compare. If a photo is already very large (over about 4000 px), suggest `--scale 2` first.

## Windows (PowerShell)

The script is for macOS and Linux. On Windows, do the same steps by hand in PowerShell, in `$env:LOCALAPPDATA\photo-upscale`:

1. Download `https://github.com/upscayl/upscayl-ncnn/releases/download/20251207-174704/upscayl-bin-20251207-174704-windows.zip` with `Invoke-WebRequest`, check `(Get-FileHash <zip> -Algorithm SHA256).Hash` equals `1F0F65C5D2ADE866555E2AC467D35952C35A47080A4060FE56A1AB028F67258A`, then `Expand-Archive`.
2. Download the model files into `models\` from `https://raw.githubusercontent.com/upscayl/upscayl/e1aeaf1217b6061b4212b87c9fd421984f73e437/resources/models/<file>` and check each hash: `upscayl-standard-4x.bin` 713ee713b0353afaa27976f0563a64a5043bd70b9bd8936c2e26e25ebcdbcddf, `upscayl-standard-4x.param` 35330ececcea33b6c397a72548e788d5d53becee4734c50b7fada36e89f10a86 (fast: `upscayl-lite-4x.bin` 85ee266b632a765a725425ba6a5620c088c8aa2939a03063b2d83b3462724cc1, `upscayl-lite-4x.param` 22174924330297357434ad21ed0af7f4b820008d2a502b492754d130d4142714).
3. Run `upscayl-bin.exe -i <photo> -o <output> -m models -n upscayl-standard-4x -s 4`.

## Limits to tell the user when they matter

- It invents plausible detail: great for photos, textures and faces at normal size, not a way to read a blurred number plate or text that is not there.
- Works on JPG, PNG and WebP. For HEIC (iPhone), convert first (`sips -s format jpeg` on macOS).
- Needs a graphics chip the engine can use (every Mac and most PCs). If it says no GPU is found, there is no slow CPU mode: tell the user plainly and stop.

Credits: Upscayl engine (upscayl/upscayl-ncnn, AGPL-3.0) and models (upscayl/upscayl), based on Real-ESRGAN by Xintao Wang.
