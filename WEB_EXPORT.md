# VIRTUAL STRIDE GB — 網頁版 (HTML5 / WebGL) 匯出指南

本專案所有遊戲邏輯皆使用 **GDScript** 撰寫，渲染器亦已設為 **`Compatibility`**，並已預先建立單執行緒 **Web** 匯出預設（`export_presets.cfg`），可直接部署至 Itch.io、GitHub Pages 或任意靜態網頁伺服器（無須額外設定 COOP/COEP 標頭）。

---

## 匯出步驟

### 1. 下載標準版（非 .NET）Godot 與匯出範本
> 由於目前開發環境使用的是 Godot .NET 版（為了執行 `godot_mcp` 外掛），而 Godot 4 的 .NET 版不支援直接匯出網頁版，因此匯出時請使用**標準版 Godot 4.7（Standard）**：
1. 下載標準版 **Godot 4.7**（非 Mono / .NET 版）。
2. 在標準版編輯器內：**編輯器 → 管理匯出範本（Manage Export Templates）→ 下載並安裝**。

### 2. 建立乾淨的匯出複本（不影響本機開發與 Git）
為避免標準版 Godot 讀取到 `.csproj` 或 `godot_mcp` C# 外掛而跳出警告，建議複製一份暫存目錄匯出（或暫時移除後不提交）：
1. 複製整個 `mecha-game` 資料夾到例如 `D:\export_tmp\mecha-game`。
2. 在該複本中刪除：
   - `addons/godot_mcp/`
   - `MechaGame.csproj`、`MechaGame.sln`
3. 開啟複本的 `project.godot`，移除：
   - `config/features` 裡的 `"C#"`
   - `[dotnet]` 區塊
   - `[editor_plugins]` 的 `res://addons/godot_mcp/plugin.cfg`

### 3. 匯出網頁版
1. 用 **標準版 Godot** 開啟該複本專案。
2. 選擇 **專案 → 匯出（Export）**，點選已設定好的 **`Web`** 預設。
3. 點擊 **匯出專案（Export Project）**，輸出至 `build/web/index.html`。
4. 將 `build/web/` 整個資料夾壓縮上傳至 Itch.io，或使用任意本地 HTTP 伺服器（例如 `python -m http.server 8080`）開啟 `http://localhost:8080` 即可遊玩。

---

## 網頁版注意事項
- **手機瀏覽器觸控模式**：遊戲內建多點觸控虛擬按鍵（[touch_controls.gd](scripts/ui/touch_controls.gd)），在手機／平板上偵測到觸控會自動顯示：**左半邊滑動虛擬搖桿**、**右下角按住射擊**、**右上角 `[II]` 暫停鈕**（PC 上預設隱藏，按 `F3` 可預覽介面）。
- **最高分存檔**：使用 `user://save.cfg`，在瀏覽器中會自動寫入 IndexedDB 持久化保存。
- **字體顯示**：本專案使用 `SystemFont`（`Microsoft JhengHei` / `sans-serif` fallback）與關閉抗鋸齒設定；在非 Windows 瀏覽器上若希望字型風格完全一致，未來可將一份輕量繁中點陣 `.ttf/.woff2` 放進專案並於 `PixelFontHelper` 改用 `ResourceLoader` 載入。
