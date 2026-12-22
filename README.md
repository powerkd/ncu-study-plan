# 訊號日誌 Signal Log（通訊所讀書計畫）（NCU Study Plan）

[![Build](https://github.com/powerkd/ncu-study-plan/actions/workflows/build.yml/badge.svg)](https://github.com/powerkd/ncu-study-plan/actions/workflows/build.yml)

一個用 SwiftUI 寫的 iPhone 讀書計畫 app，配合我考中央大學通訊工程研究所的每日讀書規則設計。

## 讀書規則

- 每天讀 2 小時：微積分 1 小時＋《基礎線性代數》1 小時
- 兩科順序逐日對調（2026-12-21 微積分先，隔天線性代數先，依此類推），避免永遠某一科排在比較累的後半段
- 沒打工的日子 20:00–22:00 讀，打工日 23:00–01:00 讀

## 功能

- **每週班表（v1.3）**：設定週一到週日哪幾天打工，今晚時段自動依班表帶出（打工日 23:00–01:00、沒打工 20:00–22:00），並顯示判定來源；臨時變動可用「依班表／沒打工／打工日」三段開關覆寫今天
- **開始提醒通知（v1.3）**：可開啟每週重複提醒，依班表在每天開始時間跳通知（打工日 23:00、沒打工 20:00），改班表會自動重新排程
- **今日拆段（v1.3）**：特殊日可拆成兩段自填時間（如高鐵上＋回家後），時段區改顯示兩段文字
- **今日順序自動對調**：依日期奇偶決定哪科先，也可以按「對調今日順序」手動覆寫
- **每科 60 分鐘倒數計時器（v1.2 結束時間制）**：開始、暫停、重設，附進度條；用結束時刻反推剩餘秒數，鎖屏或切 app 回來秒數正確；同時只能跑一科，開始另一科會自動暫停目前這科；對調卡片順序不會中斷計時
- **完成通知與震動**：開始計時時排本地通知，時間到跳「讀書時間到」（app 在背景也會跳），畫面內完成時有觸覺回饋並提示換下一科；暫停或重設會取消通知
- **手動補登**：每科卡片有「已讀 +5 分／-5 分」按鈕，沒用計時器讀的時間可以補登，計時中補登會同步平移結束時間與通知
- **休息日標記**：事先約好的休息日可標記，今日進度顯示「休息日，不計缺席」，近 7 天圖表中休息日柱子是灰色
- **目前進度欄位**：每科可記錄讀到哪（如「Stewart 11.8」「第 2 章 p.28」），自動保存
- **今日總進度**：兩科合計 120 分鐘的進度條與已讀分鐘數，兩科完成顯示「今日完成」
- **紀錄保存**：每天的讀書秒數以 JSON 存進 `@AppStorage`，關掉 app 再打開會還原今天的進度
- **近 7 天統計**：Swift Charts 長條圖，今天那根是綠色，Y 軸固定 0–120 分鐘
- **月曆熱力圖（v1.4）**：整月每天一格，顏色深淺依當日總分鐘（滿 120 分鐘最深），休息日灰底標「休」，今天加綠框，可切上月／下月
- **本月統計（v1.4）**：本月總時數、微積分／線性代數各自分鐘與兩段比例條，確認兩科平均分配；近 7 天完成率（讀滿 120 分鐘天數／非休息日天數）
- **匯出／匯入備份（v1.4）**：JSON（紀錄＋休息日）與 CSV（逐日分鐘表）用系統分享匯出；匯入貼上 JSON 合併，同日期取讀較久的那筆、休息日取聯集，不會蓋掉今天正在讀的進度
- **里程碑倒數（v1.5）**：下一個檢查點（2027-02-01 寒假、2027-07-01 暑假、2027-09-01 開學、2028-02-01、2028-07-01 路線決定、2028-09-01）剩餘天數大字顯示，全部里程碑列表，已過的灰色打勾
- **弱點清單（v1.5）**：依科目分組記錄常犯錯誤，可點切換已解決（刪除線）或刪除，讀書前快速複習
- **考卷成績（v1.5）**：記錄每次練習考日期（自動今天）、科目、分數（0–100）與備註，Swift Charts 兩科不同色趨勢圖，清單新到舊可刪除
- **科目名稱可設定（v1.5 保守版）**：兩科顯示名稱可改（留空用預設微積分／線性代數），套用到卡片、順序文字、統計標籤與通知；每日各 60 分鐘暫時固定

## 開發方式

這個專案在 Windows 上用 [xtool](https://github.com/xtool-org/xtool) 開發，不需要 Mac：

- 環境：Windows + WSL（Ubuntu-24.04）、Swift 6.4.4、xtool 1.25.1、iOS 27.3 SDK
- 專案是標準 Swift Package（`Package.swift` + `xtool.yml`），目標 iOS 17
- 編譯確認（在 WSL 終端機、專案目錄下）：

```bash
xtool dev build
```

看到 `Build complete!` 就代表編譯成功。

純邏輯（順序對調、weekday 換算、備份編解碼）有單元測試，在有 Swift 工具鏈的機器上跑：

```bash
swift test
```

GitHub Actions 也會在每次 push／PR 時用 macOS runner 跑 `swift build` 與 `swift test`（見上方 badge）。專案名稱暫時保留 xtool 模板的 `HelloSwift`，確保 clone 後直接能編譯；改名列在 [ROADMAP.md](ROADMAP.md)。

## 目前限制

- **還不能裝到 iPhone**：xtool 的 Apple ID 登入目前有已知 bug（GsService2 回 HTTP 503，1.25.1 與 2.0.0-beta.4 皆然，上游 issue #538），無法簽名安裝，要等上游修復。現階段只能編譯驗證。
- **沒有 iOS 模擬器**：iOS Simulator 只能在 macOS 的 Xcode 裡跑，Windows/WSL 上沒有。開發時用畫面預覽圖對照排版，靠編譯確認程式正確；等能裝機後改用真機測試。
- **計時器結束時間制（v1.2）**：app 在背景或被凍結時，完成通知仍會準時跳，回到前景秒數自動校正；但若 app 被強制關閉，重新開啟後計時不會自動續跑（剩餘秒數有保存，按開始即可繼續）。

## 專案結構

```
Package.swift                  Swift Package 設定（iOS 17 / macOS 14）
xtool.yml                      xtool 設定（bundle ID）
Sources/HelloSwift/
  HelloSwiftApp.swift          app 入口（@main）
  ContentView.swift            主畫面：時段切換、順序、計時控制、總進度、週統計
  SubjectCard.swift            單科卡片元件（純顯示）：進度欄位＋計時顯示與按鈕
  Models.swift                 Subject、StudyRecord、BackupData、DayStat、WeakPoint、ExamScore 資料模型
  StatsView.swift              統計與備份：月曆熱力圖、本月統計、完成率、匯出／匯入
  ExamView.swift               備考內容：里程碑倒數、弱點清單、考卷成績趨勢圖、科目名稱設定
  NotificationManager.swift    本地通知：完成通知與每週開始提醒的排程與取消
  StudyLogic.swift             純邏輯：順序逐日對調判定、weekday 換算（有單元測試）
Tests/HelloSwiftTests/         單元測試（XCTest）
.github/workflows/build.yml    CI：macOS runner 跑 swift build + swift test
README.md
ROADMAP.md                     功能清單與版本規劃
```

## 後續規劃

見 [ROADMAP.md](ROADMAP.md)。
