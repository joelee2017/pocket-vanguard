# docs — Muse 分析與交辦文件

這個資料夾放 Muse（Li 的個人助理）做的代碼分析、平衡檢測與交辦規格，供反重力（Antigravity / Gemini）直接讀取施工。

## 給反重力的讀取方式

- **任務指令**：看 GitHub Issues，標題會註明要修什麼，內容是完整規格（問題、根源、修法、驗收條件）。施工前先讀 Issue 全文，做完佈署後在 Issue 留言回報 commit 與 index.pck 大小。
- **分析報告**：看本資料夾的 md 檔，都是代碼分析（未試玩），數字對照 main 分支當時版本，引用前注意報告日期與基準 commit。
- **驗證**：每次佈署後 Muse 會照往常核對 main、gh-pages 與線上檔案（pck 大小、雜湊、含 locale/strings.tsv），結果回寫 Issue 或告知 Li。

## 文件清單

- `overall-analysis-2026-12-23.md` — 整體分析彙總（基準 main 8b3b796）
- `balance-audit-2026-12-23.md` — 平衡檢測，含全彈爆發補充（基準 main 8b3b796，平衡修正已於 8e0c248 落地）
