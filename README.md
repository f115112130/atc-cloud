# ATC 即時監控（Vercel 固定網址 + 雲端 MySQL）

```
C# 程式 AtcAnalyzer ──(加密連線)──▶ 雲端 MySQL ◀──(唯讀)── Vercel /api ◀── 瀏覽器
                                       ▲
                          MySQL Workbench 也連同一個（老師看這裡）
```
Vercel 在網路上，連不到你電腦的 localhost，所以資料庫要放雲端。網頁只讀資料庫，不碰你電腦的檔案。

## 一、建雲端資料庫（TiDB Cloud Serverless，免費、相容 MySQL）
1. 到 https://tidbcloud.com 註冊 → Create Cluster → Serverless（選離台灣近的區域，例如 Tokyo）。
2. 叢集頁按 **Connect** → 選 *General* → **Generate Password**，記下：Host、Port（4000）、User（長得像 `xxxx.root`）、Password。
3. 用 MySQL Workbench 連線（Hostname=Host、Port=4000、Username、Password；SSL 選 *Require*）。
4. 開 `sql/cloud_schema.sql` 整份執行，建立資料表（`atc_mysql.sql` 含本機匯入指令，不要貼到雲端）。
5. （建議）建立只給網頁用的唯讀帳號：把 `xxxx` 換成你的前綴
   `CREATE USER 'xxxx.atcweb'@'%' IDENTIFIED BY '換成你的密碼'; GRANT SELECT ON atc.* TO 'xxxx.atcweb'@'%';`
   不能建就先用主帳號，之後再換。

## 二、讓 C# 程式寫進雲端
在程式「送到資料庫」視窗：主機=Host、埠=4000、帳號、密碼、資料庫=`atc`，按「測試連線」。
（程式會自動對非本機主機使用加密連線。）上傳後，Workbench 和網頁看到的是同一份資料。

## 三、部署到 Vercel（固定網址）
1. 把這個資料夾推到 GitHub（新 repo）。
2. https://vercel.com → Add New → Project → 選那個 repo → Framework 選 **Other** → Deploy。
3. 專案 Settings → Environment Variables 新增（Production 都勾）：
   `DB_HOST`、`DB_PORT`（4000）、`DB_USER`（建議唯讀帳號）、`DB_PASSWORD`、`DB_NAME`（atc）
4. Deployments → 最新一筆 → Redeploy（讓變數生效）。
5. 網址固定為 `https://專案名.vercel.app`。先開 `/api/health`，看到 `{"db":"ok"...}` 就是接通了。

不用 GitHub 的話：安裝 Node 後在此資料夾執行 `npx vercel` 再 `npx vercel --prod`。

## 即時性
網頁每 2 秒向 /api 抓一次；Vercel 邊緣快取 2 秒，所以資料上傳後最多約 2～7 秒就會出現在網頁。

## 注意
- 網址公開，任何人拿到連結都看得到資料；資料庫密碼只在 Vercel 環境變數，不在網頁裡。
- 網頁沒有任何寫入功能；查詢字串一律用參數，不會被 SQL 注入。
- 從音檔估計出來的電報 `crc_ok=0`，網頁上標示「估計」。
