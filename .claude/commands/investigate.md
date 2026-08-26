# 調查 production bug(唯讀)

客戶回報了一個問題,要到 production 上查出根因。**這個模式只做調查,不改資料。**

使用者會貼描述和截圖。理想上帶這幾格,但缺了就用手上有的推進、必要時再問:

```
症狀:
回報者/受影響帳號:
可查的識別子:domain / company_id / user email
發生時間(大概就好):
預期 vs 實際:
```

---

## 鐵則

1. **不寫入 production。** 一次都不行,即使根因很明顯、修起來只要一行。
   調查的產出是「建議的後續動作」,執行與否是使用者的決定。
2. **不重跑會產生副作用的東西。** 不要 enqueue job、不要重新觸發搜尋、不要打
   Snov / OpenAI / SendGrid 的寫入端點。要探活外部 API 只能用 GET,而且要在報告裡註明。
3. **不擴大戰場。** 查到根因就停,不要順手重構、不要開始改 code。
   修復方案寫進報告,等使用者說要做。

## 流程

### 1. 定位

從症狀抓出「可以拿去查的識別子」——domain、company_id、user email、時間窗。
沒有識別子就先問,不要瞎猜。

然後讀對應的 feature doc(`matthew-api/CLAUDE.md` 有索引表),不要憑印象查 model:

| 症狀關鍵字 | 先讀 |
|---|---|
| 搜尋公司、網址錯誤、公司資訊沒出來 | `matthew-api/docs/search-company.md` |
| 聯絡人、prospect、Snov | `matthew-api/docs/search-contacts.md` |
| Email 狀態、驗證、不驗證就有狀態 | `matthew-api/docs/email-verification.md` |
| 批次、CSV/Excel 匯入 | `matthew-api/docs/batch_domain_search.md`、`docs/excel-batch-search.md` |
| 地圖搜尋 | `matthew-api/docs/map-search-async-polling.md` |
| 點數扣款不對 | `matthew-api/docs/credit.md` |
| 客戶/名單管理 | `matthew-api/docs/customer-management.md` |

也翻一下 `matthew-api/docs/investigations/` —— 同一個 bug 很可能查過了。

### 2. 寫唯讀腳本

腳本寫到 scratchpad,用 `./prod-run.sh` 送上去:

```bash
./prod-run.sh < /path/to/scratchpad/investigate.rb
```

`prod-run.sh` 會把腳本包進 `ActiveRecord::Base.while_preventing_writes`,任何寫入
直接丟 `ActiveRecord::ReadOnlyError`。**絕對不要為了繞過它而帶 `APPLY=1`。**
(護欄只擋 DB;外部 API 呼叫和 Sidekiq enqueue 要靠自己避開。)

不要用 `prod-console.sh` —— 那是互動式 IRB,給人用的。

腳本風格照 `matthew-api/docs/investigations/scripts/` 的既有樣子:
開頭一段註解說明「查什麼、為什麼」,用 `section("N. 標題")` 分節,每節印可讀的結論
而不是 raw dump。一支腳本一次問完所有問題,不要來回十次。

### 3. 逐層縮小

典型的下探順序 —— 從使用者看到的那一筆往下追:

1. **那一筆資料現在長什麼樣**(status 欄位、時間戳、關聯)
2. **它的處理紀錄**(SnovSearch / job 記錄 / log 表的 status + error message)
3. **同類是否普遍**(同時間窗的成功/失敗分佈 —— 這決定是個案還是事故)
4. **程式路徑**(回到 code 讀:什麼情況會走到這個狀態)

第 3 步很關鍵:先確認影響範圍是 1 筆還是 700 筆,再決定要花多少力氣。

### 4. 產出報告

骨架照 `matthew-api/docs/investigations/2026-07-24-snov-outage.md`:

- **TL;DR** —— 一段話講完根因和影響
- **症狀樣本** —— 帶真實 id 的那一筆,證明講的是同一件事
- **根因** —— 程式碼哪一行 / 哪個條件造成的,附 `file_path:line`
- **影響範圍** —— 幾筆、什麼時間窗、還在持續嗎
- **建議動作** —— 分成「程式修復」「資料回補」「不處理」,各自講清楚代價

報告先在對話裡給。使用者說要留檔,才寫進 `matthew-api/docs/investigations/YYYY-MM-DD-<slug>.md`,
腳本一起收進 `scripts/`。一次性的小問題就留在 scratchpad,不要污染 docs。

### 5. 如果要修資料

修復腳本一律:預設 dry-run 只印計畫,`APPLY=1` 才寫入,照
`scripts/places_dedupe_google_place_id.rb` 的寫法。
**dry-run 結果給使用者看過、明確說要跑,才跑 APPLY。**

---

## 卡住的時候

查了兩三輪還定位不出來,就把「已經排除什麼、還缺什麼資訊」講清楚並停下來問,
不要繼續無方向地撈資料。缺的往往是使用者才知道的東西(哪個帳號、幾點、點了什麼)。
