# 通訊所讀書計畫（NCU Study Plan）

一個用 SwiftUI 寫的 iPhone 讀書計畫 app，配合我考中央大學通訊工程研究所的每日讀書規則設計。

## 讀書規則

- 每天讀 2 小時：微積分 1 小時＋《基礎線性代數》1 小時
- 兩科順序逐日對調（2026-12-21 微積分先，隔天線性代數先，依此類推），避免永遠某一科排在比較累的後半段
- 沒打工的日子 20:00–22:00 讀，打工日 23:00–01:00 讀

## 功能

- **打工／沒打工切換**：自動顯示今晚的讀書時段
- **今日順序自動對調**：依日期奇偶決定哪科先，也可以按「對調今日順序」手動覆寫
- **每科 60 分鐘倒數計時器**：開始、暫停、重設，附進度條，跑完顯示完成勾勾
- **目前進度欄位**：每科可記錄讀到哪（如「Stewart 11.8」「第 2 章 p.28」），自動保存
- **今日總進度**：兩科合計 120 分鐘的進度條與已讀分鐘數，兩科完成顯示「今日完成」
- **紀錄保存**：每天的讀書秒數以 JSON 存進 `@AppStorage`，關掉 app 再打開會還原今天的進度
- **近 7 天統計**：Swift Charts 長條圖，今天那根是綠色，Y 軸固定 0–120 分鐘

## 開發方式

這個專案在 Windows 上用 [xtool](https://github.com/xtool-org/xtool) 開發，不需要 Mac：

- 環境：Windows + WSL（Ubuntu-24.04）、Swift 6.4.4、xtool 1.25.1、iOS 27.3 SDK
- 專案是標準 Swift Package（`Package.swift` + `xtool.yml`），目標 iOS 17
- 編譯確認（在 WSL 終端機、專案目錄下）：

```bash
xtool dev build
```

看到 `Build complete!` 就代表編譯成功。專案名稱暫時保留 xtool 模板的 `HelloSwift`，確保 clone 後直接能編譯；改名列在 [ROADMAP.md](ROADMAP.md)。

## 目前限制

- **還不能裝到 iPhone**：xtool 的 Apple ID 登入目前有已知 bug（GsService2 回 HTTP 503，1.25.1 與 2.0.0-beta.4 皆然，上游 issue #538），無法簽名安裝，要等上游修復。現階段只能編譯驗證。
- **沒有 iOS 模擬器**：iOS Simulator 只能在 macOS 的 Xcode 裡跑，Windows/WSL 上沒有。開發時用畫面預覽圖對照排版，靠編譯確認程式正確；等能裝機後改用真機測試。
- **計時器是逐秒扣減制**：app 被系統凍結或關閉時計時會停，背景計時的準確性改進列在 ROADMAP。

## 專案結構

```
Package.swift                  Swift Package 設定（iOS 17 / macOS 14）
xtool.yml                      xtool 設定（bundle ID）
Sources/HelloSwift/
  HelloSwiftApp.swift          app 入口（@main）
  ContentView.swift            主畫面：時段切換、順序、總進度、週統計
  SubjectCard.swift            單科卡片元件：進度欄位＋計時器
  Models.swift                 StudyRecord、DayStat 資料模型
README.md
ROADMAP.md                     功能清單與版本規劃
```

## 後續規劃

見 [ROADMAP.md](ROADMAP.md)。
