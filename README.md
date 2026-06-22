# LoRA Curation Tool

A PowerShell-based image curation tool for selecting training images for LoRA models.

## Requirements

- Windows 10/11
- PowerShell 5.x (built-in)

## Setup

1. Open `curate_tool.ps1` in a text editor
2. Set `$BaseDir` to your generated images folder
3. Set `$ExportDir` to where approved images should be copied
4. Set `$OutfitKeys` to match your outfit subfolder names

### Expected folder structure

```
BaseDir/
  outfit1/
    pose01_01.png
    pose01_02.png
    ...
  outfit2/
    pose01_01.png
    ...
```

## Usage

```powershell
.\curate_tool.ps1
```

## Default Key Bindings

| Key | Action |
|-----|--------|
| Right / Down | Next image |
| Left / Up | Previous image |
| Space | Toggle APPROVED |
| E | Soft-delete (moves to .trash) |
| W | Undo last delete |
| Enter | Export all approved images |
| Escape | Quit |

Keys can be changed in the `$KeyConfig` section at the top of the script.

## Features

- **Soft delete**: deleted images go to `.trash` subfolder, not permanently removed
- **APPROVED lock**: approved images cannot be accidentally deleted
- **Undo**: restore last deleted image with one key
- **Pose boundary warning**: red banner appears when moving to a new pose/outfit
- **Export**: copies all approved images to `$ExportDir` with original folder structure
- **Resizable window**: drag or maximize the window to enlarge the image view
