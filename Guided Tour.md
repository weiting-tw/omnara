# Guided Tour — 建置、測試與在 NAS 上部署 Omnara

這份 Guided Tour 幫助你在本機建立、測試 Omnara，並說明如何把服務遷移/部署到 NAS（或其他自託管環境）。內容包含必要條件、快速命令、測試流程、以及除錯與安全注意事項。

---

## 1. 前置條件
- 本機/目標機器需安裝：`docker`、`docker compose`（v2）、`python>=3.10`（若要在本機跑 Python 程式）、`node` + `npm`（若要啟動前端）。
- 建議在開發機有 Docker 可用來避免系統 Python 版本衝突。
- 如果要在 NAS（例如 Synology / QNAP / Home NAS）部署，請先確認 NAS 支援 Docker 或者 container runtime，並注意 CPU 架構（x86_64 或 arm64）。

## 2. 檔案與重要路徑
- 專案根目錄：包含 `docker-compose.yml`、`backend/`、`servers/`、`frontend/web/`、`shared/` 等。
- 重要腳本：
  - `dev-start.sh`：開發用一鍵啟動（會用 Docker 啟動 DB，並在本機啟動 backend/servers）
  - `scripts/init-db.sh`：在 `shared/` 下執行 alembic migration
  - `scripts/generate_jwt_keys.py`：產生 JWT private/public keys

## 3. 本機建置（Docker Compose，推薦）
1. 準備 `.env`（於 repo 根）
   - 必要欄位（至少於開發時）：
     ```text
     ENVIRONMENT=development
     DEVELOPMENT_DB_URL=postgresql://agent_user:agent_password@postgres:5432/agent_dashboard
     MCP_SERVER_PORT=8080
     API_PORT=8000
     SUPABASE_URL=https://<your>.supabase.co
     SUPABASE_ANON_KEY=<anon_key>
     SUPABASE_SERVICE_ROLE_KEY=<service_role_key>
     JWT_PRIVATE_KEY='-----BEGIN PRIVATE KEY-----\n...\n-----END PRIVATE KEY-----'
     JWT_PUBLIC_KEY='-----BEGIN PUBLIC KEY-----\n...\n-----END PUBLIC KEY-----'
     ```
   - 注意：多行 private/public key 請用單行字串與 `\n` 轉譯或用 `python scripts/generate_jwt_keys.py` 產生後手動貼上。

2. 啟動整個開發堆疊（含 Postgres、migrations、MCP、backend）：
   ```bash
   docker compose up -d --build
   ```
   - `db-init` 服務會在啟動時執行 Alembic migration（one-shot，執行完會 exit 0）。

3. 檢查服務狀態與日誌：
   - 容器狀態：`docker compose ps --all`
   - 後端日誌：`docker compose logs -f backend`
   - MCP 日誌：`docker compose logs -f mcp-server`
   - 前端（若用 Vite）：`tail -f /tmp/frontend-dev.log` 或在 `frontend/web` 目錄用 `npm run dev`。

## 4. 前端開發流程
1. 進入 `frontend/web`：`cd frontend/web`
2. 建 `.env`（參考 `frontend/web/.env.example`），確保：
   - `VITE_API_URL=http://localhost:8000`
   - `VITE_SUPABASE_URL` 與 `VITE_SUPABASE_ANON_KEY` 已設定
3. 安裝套件：`npm ci`
4. 啟動 dev server（背景）：`npm run dev -- --host 0.0.0.0`（logs 存在 `/tmp/frontend-dev.log`）

## 5. 產生 JWT key（供 API key 簽章）
- 可使用專案內的腳本產生：
  ```bash
  python scripts/generate_jwt_keys.py
  ```
- 或用 `openssl`：
  ```bash
  openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out jwt_private.pem
  openssl rsa -pubout -in jwt_private.pem -out jwt_public.pem
  ```
- 把輸出 private/public key 加入到 `.env` 的 `JWT_PRIVATE_KEY` / `JWT_PUBLIC_KEY`（注意格式與轉義）

## 6. 建立 Supabase 帳號與測試 token
- 在 Supabase Dashboard 建 user，或直接用 API signup。
- 以 user sign-in 取得 `access_token`（範例）：
  ```bash
  # 使用 supabase-js 或 curl（form 或 json 請求取決於 endpoint）
  curl -X POST "https://<SUPABASE_URL>/auth/v1/token?grant_type=password" \
    -H "apikey: <ANON_KEY>" \
    -H "Content-Type: application/x-www-form-urlencoded" \
    --data-urlencode "email=test@example.com" --data-urlencode "password=Secret123!"
  ```

## 7. 在 Dashboard 建立本地 API Key（給 CLI / MCP 用）
- 方法一（推薦：透過 UI）
  - 打開 `http://localhost:5173` → 登入 → Dashboard → API Keys → Create → 複製 raw key
- 方法二（API，自動化）：先以 Supabase user 取得 `access_token`，然後呼叫後端 endpoint：
  ```bash
  curl -X POST http://localhost:8000/api/v1/auth/api-keys \
    -H "Authorization: Bearer <ACCESS_TOKEN>" \
    -H "Content-Type: application/json" \
    -d '{"name":"local-cli-key","expires_in_days":3650}'
  ```
- 建立成功後會回傳 `api_key`，把它存到 `~/.omnara/credentials.json`：
  ```json
  { "write_key": "<API_KEY>" }
  ```
  並設定檔案權限 `chmod 600 ~/.omnara/credentials.json`

## 8. 在本機使用 Omnara CLI / SDK（連到本地服務）
- 設定環境（臨時）：
  ```bash
  export OMNARA_API_KEY="$(jq -r .write_key ~/.omnara/credentials.json)"
  export OMNARA_BASE_URL="http://localhost:8000"
  ```
- 用 CLI 啟 headless（示範）：
  ```bash
  python -m omnara.cli headless --api-key "$OMNARA_API_KEY" --base-url "http://localhost:8000" --prompt "Help me refactor this module"
  ```
- 或在 Python 中用 SDK：
  ```python
  from omnara import OmnaraClient
  client = OmnaraClient(api_key='<API_KEY>', base_url='http://localhost:8000')
  client.send_message('Hello world', agent_type='Claude Code')
  ```

## 9. 啟動 Headless Agent（步驟與注意事項）
- Headless runner 位置：`integrations/headless/claude_code.py`。可由 `omnara` CLI 的 `headless` 子指令啟動。
- 依賴：若要與 Claude Code SDK 整合需安裝 `claude_code_sdk`；如果沒有，可用開發 mock 測試（專案內已有 dev mock 支援）。
- 範例：使用已儲存的 API key（我們已在前面示範建立並保存）
  ```bash
  export OMNARA_API_KEY="$(jq -r .write_key ~/.omnara/credentials.json)"
  python -m omnara.cli headless --api-key "$OMNARA_API_KEY" --base-url "http://localhost:8000" --prompt "Start a quick local session"
  ```

## 10. 測試流程（單元 / 整合測試）
-單元測試（跳過 integration）：
  ```bash
  python -m pytest -m "not integration"
  # 或使用 Makefile
  make test-unit
  ```
- 整合測試（需要外部服務）：
  ```bash
  # 需設定 SUPABASE_*、JWT keys、DB 等 env
  python -m pytest -m integration
  ```
- 若要跑 coverage：`make test-coverage`

## 11. 常見問題與除錯指令
- Invalid API key / Could not validate credentials：
  - 檢查 `SUPABASE_*` 是否為真實值（非 placeholder）
  - 檢查 `~/.omnara/credentials.json` 中 `write_key` 是否為 API key
  - 日誌：`docker compose logs -f backend`，關鍵字 `Invalid API key` 或 `Could not validate credentials`
- `supabaseUrl is required`（前端）：
  - 檢查 `frontend/web/.env` 是否含 `VITE_SUPABASE_URL` 與 `VITE_SUPABASE_ANON_KEY`，重啟 Vite
- DB migration 問題：
  - 手動執行：`cd shared && alembic upgrade head`（在 container 或具備相依的環境中執行）
  - Docker 內 `db-init` 會自動跑 alembic（one-shot container）
- 查看容器：`docker compose ps --all`

## 12. 在 NAS 上部署（注意事項）
- 檔案與持久化：
  - 建議把 PostgreSQL 資料儲存在 NAS 的資料盤（`volumes:` 指向 NAS 路徑），確保權限正確。
  - `docker-compose.yml` 中的 `volumes` 可改為 NAS 的絕對路徑或 named volume。
- CPU 架構：
  - 若 NAS 為 ARM（aarch64），請確認要使用的 base image 支援該架構，或使用 `docker buildx` 建 multi-arch 映像。
  - 範例使用 `docker buildx`：
    ```bash
    docker buildx create --use
    docker buildx build --platform linux/amd64,linux/arm64 -t <registry>/omnara-backend:latest --push -f docker/backend.Dockerfile .
    ```
  - 或在 x86 機器 build 好並推到私有 registry，再在 NAS pull。
- 運行服務：
  - 在 NAS 上安裝 Docker Compose（或使用 Portainer），上傳 `docker-compose.yml` 與 `.env`，執行：
    ```bash
    docker compose up -d --build
    ```
  - 若在 NAS 上無法 build（缺工具），建議在開發機 build 並推到映像倉庫，再在 NAS pull。
- 網路與公開：
  - 若要從外網存取，建議在 NAS 前端放一個反向代理（例如 nginx 或 Caddy），並套用 TLS（Let's Encrypt）。
  - 若僅內網使用，確保防火牆與路由設定允許內部存取 `8000/8080/5173` 等。

## 13. 安全建議
- 永遠不要把 `JWT_PRIVATE_KEY`、`SUPABASE_SERVICE_ROLE_KEY` 或 `OMNARA_API_KEY` 推到 git。使用 `.gitignore` 忽略 `.env`。
- 憑證檔案權限：`chmod 600 ~/.omnara/credentials.json`。
- 若 key 外洩，立刻在 Dashboard 撤銷／刪除該 key 並重置。

## 14. 進階設定：使用反向代理 (Reverse Proxy) 進行部署

當您將 Omnara 部署在 NAS 或任何伺服器上，並希望從外部網路（網際網路）安全、方便地存取時，強烈建議使用反向代理。

**為什麼要用反向代理？**

*   **簡潔的網址**：您可以使用自訂的網域名稱（例如 `omnara.yourdomain.com`）來存取服務，而不需要記住 IP 位址和 Port。
*   **集中管理**：將所有服務統一在一個入口點後方，方便管理。
*   **提升安全性**：可以輕鬆地為您的服務啟用 HTTPS (SSL/TLS)，對所有傳輸的資料進行加密，防止竊聽。

**設定範例**

大多數 NAS 系統（如 Synology、QNAP）都內建了圖形化的反向代理設定介面。您也可以使用 Nginx, Traefik, 或 Caddy 等工具來手動設定。

以下是一個典型的設定範例，假設您 NAS 的區域網路 IP 是 `192.168.1.100`：

1.  **前端 (Frontend)**:
    *   **來源**: `https://omnara.yourdomain.com`
    *   **目的地**: `http://192.168.1.100:5173`

2.  **後端 API (Backend)**:
    *   **來源**: `https://api.omnara.yourdomain.com`
    *   **目的地**: `http://192.168.1.100:8000`

3.  **MCP 伺服器 (MCP Server)**:
    *   **來源**: `https://mcp.omnara.yourdomain.com`
    *   **目的地**: `http://192.168.1.100:8080`

**進行必要的設定更新**

當您完成反向代理的設定後，還需要更新 Omnara 的設定檔，讓各個元件知道新的存取位置：

1.  **更新前端設定**:
    *   編輯 `frontend/web/.env` 檔案。
    *   將 `VITE_API_URL` 更新為您的後端 API 網址：
      ```
      VITE_API_URL=https://api.omnara.yourdomain.com
      ```

2.  **更新 CLI 工具設定**:
    *   當您在任何電腦上使用 `omnara` CLI 時，需透過 `--base-url` 參數指向您的 MCP 伺服器網址：
      ```bash
      omnara --base-url https://mcp.omnara.yourdomain.com
      ```

透過這樣的設定，您就可以從任何地方，用安全、專業的方式存取您自行託管的 Omnara 服務了。

---

如果你要我把這份文件放到專案根（我已新增本檔），或另外把示範腳本放到 `scripts/` 供 CI/NAS 使用，我可以繼續幫你加入自動化腳本（例如 `scripts/create_local_api_key.sh`）。要我做哪一項？