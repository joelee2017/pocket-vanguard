---
name: mecha-art-pipeline
description: >-
  Standard workflow to design, convert, and register new 4-shade Game Boy pixel
  art mechas (44x44) and enemies (16x16 / 24x24) for VIRTUAL STRIDE GB.
  Use whenever the user asks to create a new mecha, add a new playable unit, or
  generate new pixel art sprites for this project.
---

# VIRTUAL STRIDE GB — 機甲與單位美術生產管線

本專案全數美術嚴格使用 **4 色階灰階 PNG**（`S0=255`, `S1=168`, `S2=84`, `S3=0`），由遊戲內 `PaletteLayer` Shader 統一映射到目前色盤。

## Step 1：使用 `image-generator` 生成原圖

呼叫 `image-generator` subagent，**必須包含以下規範**：
- **佈局（主角機甲固定 2×2 四格）**：
  - 純白底 `#FFFFFF`（Solid pure white background ONLY），無格線、無地面陰影、無文字。
  - 左上 `idle_0`（待機面向右）、右上 `idle_1`（呼吸微蹲）、左下 `dash_0`（前傾衝刺）、右下 `fire_0`（開火姿態）。
- **風格關鍵字**：
  - `16-bit Neo Geo / Metal Slug / Armored Trooper VOTOMS inspired SD tactical mecha`
  - `Bold clean 1px dark outline, flat cel-shaded armor blocks with 3-4 clear tones, glowing visor optics`
- **機體描述**：依需求填入機型特徵（例如重裝大盾、高機動雙刀、四足砲台等）。

## Step 2：執行線條保留 4 色階轉檔管線

使用專案內建工具 `tools/convert_sprite_sheet.ps1`：

```powershell
powershell -ExecutionPolicy Bypass -File "d:\project\mecha-game\tools\convert_sprite_sheet.ps1" `
  -InputImage "<生圖產生的 .jpg/.png 路徑>" `
  -Prefix "<機體英文前綴，例如 shield_mecha>" `
  -Cols 2 -Rows 2 -TargetSize 44 -EmissiveMode auto `
  -PreviewPath "<artifact scratch 目錄>\preview_<prefix>.png"
```

### 參數調校指南
- `-EmissiveMode`：`auto`（預設，自動偵測高飽和亮色鏡頭／火光）、`amber`、`green`、`red`、`cyan`。
- `-DarkThreshold` / `-DarkRatioMin`（預設 `0.24` / `0.26`）：若臉部或裝甲刻線太淡，可微升 `-DarkThreshold` 至 `0.28` 或降低 `-DarkRatioMin` 至 `0.20`。
- 產出後務必用 `read_file` 檢視 `-PreviewPath` 的三色盤對比圖，確認臉部刻線與 1px 外框清晰無白化或糊成一片。

## Step 3：註冊進 `MechaData`（免改程式）

1. 在 `res://data/mechas/<id>.tres` 建立一份 `MechaData` Resource，指派產出的 4 張 PNG（`tex_idle_0`、`tex_idle_1`、`tex_dash_0`、`tex_fire_0`）與機體數值（`move_speed`、`max_hp`、`muzzle_offset`）。
2. 將該 `.tres` 加入 `scripts/player.gd` 的 `DEFAULT_MECHAS`（或場景屬性檢查器的 `Mechas` 陣列）。
3. 按 `F5` 執行遊戲並用 `F2` 切換至新機體驗證。
