# Symphony - Hướng Dẫn Sử Dụng (Tiếng Việt)

> **Dịch vụ tự động hóa AI** — Biến ticket Linear thành code hoàn chỉnh, không cần giám sát thủ công.

---

## Mục lục

1. [Giới thiệu](#1-giới-thiệu)
2. [Điều kiện tiên quyết](#2-điều-kiện-tiên-quyết)
3. [Các tính năng nổi bật](#3-các-tính-năng-nổi-bật)
4. [Cách hoạt động](#4-cách-hoạt-động)
5. [Demo](#5-demo)
6. [Hướng dẫn cài đặt](#6-hướng-dẫn-cài-đặt)
7. [Hướng dẫn sử dụng](#7-hướng-dẫn-sử-dụng)
8. [Cấu trúc thư mục dự án](#8-cấu-trúc-thư-mục-dự-án)
9. [Cấu hình WORKFLOW.md chi tiết](#9-cấu-hình-workflowmd-chi-tiết)
10. [Câu hỏi thường gặp (FAQ)](#10-câu-hỏi-thường-gặp-faq)
11. [Xử lý lỗi thường gặp](#11-xử-lý-lỗi-thường-gặp)
12. [Thuật ngữ](#12-thuật-ngữ)

---

## 1. Giới thiệu

### Symphony là gì?

**Symphony** là một dịch vụ nền (daemon) do OpenAI phát triển, tự động theo dõi bảng công việc trên **Linear** và phân công **Codex** (AI agent) thực hiện từng ticket một cách tự động — từ viết code, tạo PR, cho đến merge.

Thay vì bạn phải ngồi giám sát từng lệnh AI chạy, Symphony làm điều đó cho bạn: nó chạy liên tục nền, nhặt việc từ Linear, tạo môi trường làm việc riêng biệt cho từng ticket, rồi để Codex tự hoàn thành.

### Vấn đề Symphony giải quyết

Khi sử dụng AI agent để viết code, bạn thường phải:
- Tự chạy lệnh cho từng task
- Giám sát agent đang làm gì
- Phân công ticket thủ công

Symphony giải quyết bằng cách:
- **Tự động phát hiện ticket mới** từ Linear (poll mỗi 30 giây)
- **Tạo workspace riêng** cho từng ticket (không bị conflict)
- **Chạy Codex song song** cho nhiều ticket cùng lúc
- **Tự retry** khi agent gặp lỗi

### Ai nên sử dụng?

- **Engineering team** đang dùng Linear để quản lý công việc
- **Developer** muốn tự động hóa các task lặp đi lặp lại
- **Tech lead** muốn quản lý công việc ở cấp cao hơn thay vì giám sát từng dòng code

> ⚠️ **Lưu ý:** Symphony là bản preview thử nghiệm, dành cho môi trường tin cậy (trusted environments). Không dùng cho production chưa hardened.

---

## 2. Điều kiện tiên quyết

### Bắt buộc (Required)

| Tool | Phiên bản | Mục đích | Cách kiểm tra |
|------|-----------|----------|---------------|
| Elixir | ~> 1.19 | Runtime chính | `elixir --version` |
| Erlang/OTP | OTP 28 | Nền tảng Elixir | `erl -eval 'erlang:display(erlang:system_info(otp_release))' -s init stop` |
| Git | bất kỳ | Clone workspace | `git --version` |
| Codex CLI | mới nhất | AI agent chạy code | `codex --version` |

### Khuyến dùng (Recommended)

| Tool | Phiên bản | Mục đích | Cách kiểm tra |
|------|-----------|----------|---------------|
| mise | mới nhất | Quản lý phiên bản Elixir/Erlang | `mise --version` |

### Dịch vụ ngoài (External Services)

| Dịch vụ | Mục đích | Cách lấy |
|---------|---------|---------|
| Linear account | Issue tracker — nơi Symphony đọc ticket | [linear.app](https://linear.app) |
| Linear API Key | Xác thực với Linear | Linear → Settings → Security & access → Personal API keys |
| OpenAI API Key | Codex cần để chạy AI | Được cấu hình trong Codex, không phải Symphony |

### Kiểm tra nhanh môi trường

```bash
# Cài mise xong, chạy:
mise exec -- elixir --version
# Kết quả mong đợi: Elixir 1.19.x (compiled with Erlang/OTP 28)

codex --version
# Kết quả mong đợi: codex x.x.x

echo $LINEAR_API_KEY
# Kết quả mong đợi: lin_api_xxxxx...
```

---

## 3. Các tính năng nổi bật

| Tính năng | Mô tả | Lợi ích |
|-----------|-------|---------|
| **Tự động poll Linear** | Quét Linear mỗi N giây (mặc định 30s), phát hiện ticket mới | Không cần thao tác thủ công khi có việc mới |
| **Workspace cô lập** | Mỗi ticket có thư mục riêng, Codex chỉ làm việc trong đó | Các ticket không ảnh hưởng lẫn nhau |
| **Chạy song song** | Xử lý tối đa N ticket cùng lúc (mặc định 10) | Tăng tốc độ xử lý |
| **Tự động retry** | Khi agent thất bại, tự thử lại với exponential backoff | Ổn định khi mạng hoặc Codex gặp sự cố |
| **Hot reload cấu hình** | Đọc lại `WORKFLOW.md` khi file thay đổi, không cần restart | Cập nhật hành vi agent không làm gián đoạn |
| **Reconciliation** | Kiểm tra lại trạng thái ticket mỗi tick, dừng agent khi ticket đã Done | Không lãng phí tài nguyên |
| **Dashboard web** | Giao diện LiveView theo dõi trạng thái realtime (tùy chọn) | Quan sát dễ dàng |
| **linear_graphql tool** | Cho phép Codex gọi trực tiếp Linear GraphQL API trong session | Agent tự cập nhật trạng thái ticket |

---

## 4. Cách hoạt động

### Kiến trúc tổng quan

```
┌─────────────────────────────────────────────────────────────────┐
│                        SYMPHONY SERVICE                          │
│                                                                  │
│  ┌──────────────┐    ┌──────────────┐    ┌───────────────────┐  │
│  │   Linear     │    │ Orchestrator │    │  Agent Runner(s)  │  │
│  │   Client     │───▶│   (poll      │───▶│                   │  │
│  │  (GraphQL)   │    │    loop)     │    │  ┌─────────────┐  │  │
│  └──────────────┘    └──────┬───────┘    │  │  Workspace  │  │  │
│                             │            │  │  (per issue)│  │  │
│  ┌──────────────┐           │            │  └─────┬───────┘  │  │
│  │  Workflow    │           │            │        │           │  │
│  │  Loader      │───────────┘            │  ┌─────▼───────┐  │  │
│  │ (WORKFLOW.md)│                        │  │  Codex CLI  │  │  │
│  └──────────────┘                        │  │ (app-server)│  │  │
│                                          │  └─────────────┘  │  │
│  ┌──────────────┐                        └───────────────────┘  │
│  │  HTTP Server │ (tùy chọn)                                    │
│  │  Dashboard   │                                               │
│  └──────────────┘                                               │
└─────────────────────────────────────────────────────────────────┘
```

### Vòng lặp chính (Poll Loop)

```
Khởi động Symphony
        │
        ▼
Đọc & validate WORKFLOW.md
        │
        ▼
Cleanup workspace cũ (terminal issues)
        │
        ▼
┌───────────────────────────┐
│      POLL TICK (mỗi N ms) │
│                           │
│  1. Reconcile agents      │
│     đang chạy             │
│           │               │
│  2. Validate config       │
│           │               │
│  3. Fetch candidate       │
│     issues từ Linear      │
│           │               │
│  4. Sort theo priority    │
│           │               │
│  5. Dispatch agents       │
│     (cho từng issue)      │
│           │               │
└───────────┬───────────────┘
            │ (lặp lại)
            ▼
    [mỗi ticket eligible]
            │
            ▼
    Tạo/reuse Workspace
            │
            ▼
    Build prompt từ template
            │
            ▼
    Launch Codex app-server
            │
            ▼
    Stream events → Orchestrator
            │
     ┌──────┴──────┐
     ▼             ▼
  Success       Failure
     │             │
     ▼             ▼
 Schedule       Retry với
continuation    backoff
```

### Trạng thái của mỗi ticket trong Symphony

```
UNCLAIMED ──▶ CLAIMED ──▶ RUNNING ──▶ RELEASED
                │                        ▲
                └──▶ RETRY_QUEUED ───────┘
```

| Trạng thái | Ý nghĩa |
|-----------|---------|
| `UNCLAIMED` | Ticket chưa được nhận |
| `CLAIMED` | Đã được đặt chỗ, chờ hoặc đang chạy |
| `RUNNING` | Agent đang làm việc |
| `RETRY_QUEUED` | Thất bại, đang chờ thử lại |
| `RELEASED` | Xong hoặc ticket không còn active |

### Vòng đời của một Agent Run

```
PreparingWorkspace
      │
      ▼
BuildingPrompt
      │
      ▼
LaunchingAgentProcess
      │
      ▼
InitializingSession
      │
      ▼
StreamingTurn ──────────────────────────────────┐
      │                                         │
      ▼                                         │
   Finishing                             (next turn nếu
      │                                  issue vẫn active)
  ┌───┴───────────────────┐
  ▼           ▼           ▼
Succeeded   Failed    TimedOut/Stalled
```

---

## 5. Demo

### Demo 1: Khởi động Symphony với WORKFLOW.md cơ bản

```bash
# Bước 1: Chuẩn bị WORKFLOW.md trong repo của bạn
cat > WORKFLOW.md << 'EOF'
---
tracker:
  kind: linear
  project_slug: "my-project-slug-abc123"
workspace:
  root: ~/symphony-workspaces
hooks:
  after_create: |
    git clone git@github.com:my-org/my-repo.git .
agent:
  max_concurrent_agents: 3
  max_turns: 20
codex:
  command: codex app-server
---

You are working on Linear issue {{ issue.identifier }}: {{ issue.title }}

Description: {{ issue.description }}
EOF

# Bước 2: Chạy Symphony
export LINEAR_API_KEY=lin_api_xxxxxxxxxxxxxxxx
./bin/symphony ./WORKFLOW.md
```

**Kết quả mẫu** (log xuất ra):
```
[info] Symphony starting up
[info] Loaded workflow from ./WORKFLOW.md
[info] Starting poll loop, interval=30000ms
[info] Poll tick: fetching candidates from Linear...
[info] Found 2 candidate issues: [ABC-42, ABC-43]
[info] Dispatching issue=ABC-42 workspace=/home/user/symphony-workspaces/ABC-42
[info] Dispatching issue=ABC-43 workspace=/home/user/symphony-workspaces/ABC-43
[info] issue_id=abc123 issue_identifier=ABC-42 session_id=thread-1-turn-1 event=session_started
```

---

### Demo 2: Chạy với Dashboard web

```bash
# Thêm --port để bật giao diện web
./bin/symphony ./WORKFLOW.md --port 4000
```

**Kết quả mẫu:**
```
[info] HTTP server started on port 4000
[info] Dashboard available at http://localhost:4000
[info] JSON API available at http://localhost:4000/api/v1/state
```

Mở trình duyệt tại `http://localhost:4000` để xem dashboard realtime với danh sách agents đang chạy, token usage, và retry queue.

---

### Demo 3: Ghi log ra file riêng

```bash
./bin/symphony ./WORKFLOW.md --logs-root /var/log/symphony --port 4000
```

**Cấu trúc log được tạo ra:**
```
/var/log/symphony/
├── symphony.log          # Log tổng hợp của service
├── ABC-42/
│   └── session.log       # Log chi tiết cho ticket ABC-42
└── ABC-43/
    └── session.log       # Log chi tiết cho ticket ABC-43
```

---

### Demo 4: Tự xây dựng Symphony bằng ngôn ngữ khác

Symphony có spec ngôn ngữ-agnostic. Bạn có thể yêu cầu Codex tự implement:

```
Implement Symphony according to the following spec:
https://github.com/openai/symphony/blob/main/SPEC.md
```

---

### Demo 5: Xem trạng thái qua JSON API

```bash
curl http://localhost:4000/api/v1/state | jq .
```

**Kết quả mẫu:**
```json
{
  "generated_at": "2026-05-02T10:30:00Z",
  "counts": {
    "running": 2,
    "retrying": 1
  },
  "running": [
    {
      "issue_identifier": "ABC-42",
      "state": "In Progress",
      "turn_count": 5,
      "last_event": "turn_completed"
    }
  ],
  "codex_totals": {
    "input_tokens": 15420,
    "output_tokens": 8731,
    "total_tokens": 24151,
    "seconds_running": 312
  }
}
```

---

## 6. Hướng dẫn cài đặt

### Cài đặt từ source (Elixir reference implementation)

```bash
# Bước 1: Clone repo
git clone https://github.com/openai/symphony
cd symphony/elixir

# Bước 2: Cài mise (quản lý Elixir/Erlang version)
# macOS
brew install mise
# Linux
curl https://mise.run | sh

# Bước 3: Trust và cài Elixir/Erlang đúng phiên bản
mise trust
mise install

# Bước 4: Xác nhận Elixir đã cài đúng
mise exec -- elixir --version
# Elixir 1.19.x (compiled with Erlang/OTP 28)

# Bước 5: Cài dependencies
mise exec -- mix setup

# Bước 6: Build binary
mise exec -- mix build

# Bước 7: Xác nhận binary đã tạo
ls -la bin/symphony
```

### Xác nhận cài đặt thành công

```bash
./bin/symphony --help
# hoặc chạy thử với WORKFLOW.md test
./bin/symphony ./WORKFLOW.md
```

### Cài đặt trên macOS

```bash
# 1. Cài mise
brew install mise

# 2. Thêm mise vào shell (bash)
echo 'eval "$(mise activate bash)"' >> ~/.bashrc
source ~/.bashrc

# 3. Clone và build
git clone https://github.com/openai/symphony
cd symphony/elixir
mise trust && mise install
mix setup && mix build
```

### Cài đặt trên Linux (Ubuntu/Debian)

```bash
# 1. Cài mise
curl https://mise.run | sh
echo 'eval "$(~/.local/bin/mise activate bash)"' >> ~/.bashrc
source ~/.bashrc

# 2. Clone và build
git clone https://github.com/openai/symphony
cd symphony/elixir
mise trust && mise install
mix setup && mix build
```

---

## 7. Hướng dẫn sử dụng

### 7.1 Khởi động service

**Cú pháp:**
```bash
./bin/symphony [WORKFLOW_PATH] [OPTIONS]
```

**Các tham số:**

| Tham số | Mô tả | Mặc định |
|---------|-------|---------|
| `WORKFLOW_PATH` | Đường dẫn tới file `WORKFLOW.md` | `./WORKFLOW.md` |
| `--logs-root <dir>` | Thư mục lưu file log | `./log` |
| `--port <number>` | Bật HTTP server tại cổng này | tắt (disabled) |

**Ví dụ:**
```bash
# Chạy đơn giản nhất
./bin/symphony

# Chỉ định workflow file
./bin/symphony /path/to/my/WORKFLOW.md

# Chạy với dashboard web
./bin/symphony ./WORKFLOW.md --port 4000

# Chạy đầy đủ
./bin/symphony ./WORKFLOW.md --port 4000 --logs-root /var/log/symphony

mise exec -- ./bin/symphony ./WORKFLOW.md --i-understand-that-this-will-be-running-without-the-usual-guardrails
```

---

### 7.2 Tạo file WORKFLOW.md cho dự án của bạn

Đây là bước quan trọng nhất khi setup Symphony mới.

**Bước 1:** Lấy `project_slug` của dự án Linear
- Vào Linear → click chuột phải vào project → Copy link
- URL dạng: `https://linear.app/my-team/project/my-project-abc123`
- `project_slug` là phần cuối: `my-project-abc123`

**Bước 2:** Tạo file `WORKFLOW.md` tối thiểu:

```markdown
---
tracker:
  kind: linear
  project_slug: "my-project-abc123"
workspace:
  root: ~/symphony-workspaces
hooks:
  after_create: |
    git clone git@github.com:my-org/my-repo.git .
agent:
  max_concurrent_agents: 5
codex:
  command: codex app-server
---

You are working on Linear issue {{ issue.identifier }}: {{ issue.title }}

Description:
{{ issue.description }}
```

**Bước 3:** Đặt biến môi trường:
```bash
export LINEAR_API_KEY=lin_api_d1AKLeFtB4jQ4HUYpSjFDEM5qVfJDub7Vx1RnPfk
```

**Bước 4:** Khởi động:
```bash
./bin/symphony ./WORKFLOW.md
```

---

### 7.3 Cấu hình Linear Workflow (trạng thái ticket)

Symphony đọc ticket theo `active_states` và dừng khi ticket ở `terminal_states`.

```yaml
tracker:
  kind: linear
  project_slug: "my-project-slug"
  active_states:          # Symphony sẽ nhận ticket ở các trạng thái này
    - Todo
    - In Progress
  terminal_states:        # Symphony dừng và cleanup khi ticket về đây
    - Done
    - Closed
    - Cancelled
    - Duplicate
```

**Lưu ý:** Bạn có thể thêm trạng thái tùy chỉnh (ví dụ: `Merging`, `Human Review`, `Rework`) nếu team dùng. Xem file `elixir/WORKFLOW.md` của repo này để tham khảo.

---

### 7.4 Cấu hình hooks (lifecycle scripts)

Hooks là các script shell chạy tại các thời điểm khác nhau trong vòng đời workspace.

| Hook | Khi nào chạy | Nếu thất bại |
|------|-------------|-------------|
| `after_create` | Khi tạo workspace mới | Hủy tạo workspace |
| `before_run` | Trước mỗi lần chạy agent | Hủy lần chạy đó |
| `after_run` | Sau khi agent kết thúc (dù thành công hay thất bại) | Log và bỏ qua |
| `before_remove` | Trước khi xóa workspace | Log và bỏ qua |

**Ví dụ hooks thực tế:**
```yaml
hooks:
  timeout_ms: 120000   # 2 phút timeout cho mỗi hook

  after_create: |
    # Clone repo vào workspace mới
    git clone --depth 1 git@github.com:my-org/my-repo.git .
    # Cài dependencies (nếu dùng mise)
    mise trust
    mise exec -- npm install

  before_run: |
    # Sync với main trước khi chạy
    git fetch origin main

  after_run: |
    # Upload log sau mỗi lần chạy (tùy chọn)
    echo "Run completed for workspace $(pwd)"

  before_remove: |
    # Cleanup trước khi xóa workspace
    echo "Removing workspace $(pwd)"
```

---

### 7.5 Cấu hình giới hạn concurrency

```yaml
agent:
  max_concurrent_agents: 10       # Tối đa 10 agents song song
  max_turns: 20                   # Mỗi agent chạy tối đa 20 turn liên tiếp
  max_retry_backoff_ms: 300000    # Thời gian retry tối đa: 5 phút

  # Giới hạn theo trạng thái ticket (tùy chọn)
  max_concurrent_agents_by_state:
    in progress: 5    # Tối đa 5 ticket "In Progress" cùng lúc
    todo: 3           # Tối đa 3 ticket "Todo" cùng lúc
```

---

### 7.6 Theo dõi qua Dashboard và API

Khi chạy với `--port`, Symphony cung cấp:

**Dashboard web** (`http://localhost:PORT/`):
- Danh sách agents đang chạy
- Retry queue
- Token usage tổng hợp
- Events gần nhất

**JSON API endpoints:**

| Endpoint | Mô tả |
|---------|-------|
| `GET /api/v1/state` | Snapshot toàn bộ trạng thái |
| `GET /api/v1/<issue_identifier>` | Chi tiết một ticket cụ thể (ví dụ: `/api/v1/ABC-42`) |
| `GET /api/v1/refresh` | Force refresh snapshot |

---

### 7.7 Chạy tests

```bash
# Full test suite (format + lint + coverage + dialyzer)
cd elixir
make all

# Chỉ chạy unit tests
mise exec -- mix test

# End-to-end test (cần LINEAR_API_KEY thực)
export LINEAR_API_KEY=lin_api_xxx...
make e2e
```

---

## 8. Cấu trúc thư mục dự án

### Source code của repo

```
symphony/
├── README.md                    # Giới thiệu tổng quan (tiếng Anh)
├── SPEC.md                      # Đặc tả kỹ thuật ngôn ngữ-agnostic
├── LICENSE                      # Apache 2.0
│
└── elixir/                      # Elixir reference implementation
    ├── bin/
    │   └── symphony             # Binary sau khi build (mix build)
    ├── lib/
    │   ├── symphony_elixir.ex   # Application root
    │   └── symphony_elixir/
    │       ├── cli.ex           # CLI entry point, parse args
    │       ├── orchestrator.ex  # Poll loop, dispatch, reconciliation
    │       ├── agent_runner.ex  # Workspace + Codex session launcher
    │       ├── workflow.ex      # Parse WORKFLOW.md (YAML front matter)
    │       ├── workflow_store.ex # Hot reload WORKFLOW.md khi thay đổi
    │       ├── config.ex        # Typed config từ workflow front matter
    │       ├── workspace.ex     # Quản lý workspace directories + hooks
    │       ├── tracker.ex       # Abstraction layer cho issue tracker
    │       ├── prompt_builder.ex # Render Liquid template thành prompt
    │       ├── path_safety.ex   # Kiểm tra workspace path safety
    │       ├── log_file.ex      # Logging ra file
    │       ├── status_dashboard.ex # Terminal status display
    │       ├── http_server.ex   # Phoenix HTTP server (optional)
    │       ├── ssh.ex           # SSH worker support
    │       ├── codex/
    │       │   ├── app_server.ex    # Codex app-server protocol client
    │       │   └── dynamic_tool.ex  # linear_graphql tool handler
    │       ├── linear/
    │       │   └── client.ex    # Linear GraphQL API client
    │       └── config/          # Config validation modules
    ├── lib/symphony_elixir_web/
    │   ├── router.ex            # Phoenix routes
    │   ├── dashboard_live.ex    # LiveView dashboard
    │   └── observability_api_controller.ex  # /api/v1/* endpoints
    ├── test/                    # ExUnit tests
    ├── config/                  # Mix config files
    ├── priv/                    # Static assets (LiveView)
    ├── WORKFLOW.md              # WORKFLOW.md mẫu cho repo này
    ├── mix.exs                  # Project manifest (dependencies, build)
    ├── mise.toml                # Elixir/Erlang version pins
    └── Makefile                 # make all, make e2e
```

### Cấu trúc workspace được tạo ra

Khi Symphony chạy, nó tạo thư mục workspaces tại đường dẫn `workspace.root` trong WORKFLOW.md:

```
~/symphony-workspaces/          # workspace.root
├── ABC-42/                     # workspace cho ticket ABC-42
│   ├── (clone của repo)        # sau khi after_create hook chạy
│   ├── src/
│   └── ...
├── ABC-43/                     # workspace cho ticket ABC-43
│   └── ...
└── ABC-100/                    # workspace cho ticket ABC-100
    └── ...
```

**Lưu ý quan trọng:**
- Mỗi ticket có workspace riêng biệt, không bị ảnh hưởng lẫn nhau
- Workspace được **giữ lại** sau khi agent hoàn thành (để tái sử dụng)
- Workspace chỉ bị **xóa** khi ticket chuyển sang terminal state (`Done`, `Closed`...)
- Codex **chỉ được phép** làm việc trong thư mục workspace của nó

---

## 9. Cấu hình WORKFLOW.md chi tiết

### Tất cả các trường cấu hình

```yaml
# ============================
# TRACKER (bắt buộc)
# ============================
tracker:
  kind: linear              # Hiện tại chỉ hỗ trợ "linear"
  endpoint: https://api.linear.app/graphql   # Mặc định, không cần đặt
  api_key: $LINEAR_API_KEY  # Hoặc dùng literal token (không khuyến dùng)
  project_slug: "abc123"    # Bắt buộc — slug của Linear project
  active_states:
    - Todo
    - In Progress
  terminal_states:
    - Done
    - Closed
    - Cancelled
    - Duplicate

# ============================
# POLLING
# ============================
polling:
  interval_ms: 30000        # Poll mỗi 30 giây (mặc định)

# ============================
# WORKSPACE
# ============================
workspace:
  root: ~/symphony-workspaces   # ~ được expand tự động
  # hoặc dùng env var:
  # root: $SYMPHONY_WORKSPACE_ROOT

# ============================
# HOOKS (tùy chọn)
# ============================
hooks:
  timeout_ms: 60000         # Timeout cho mỗi hook (mặc định 60s)
  after_create: |           # Chỉ chạy khi tạo workspace MỚI
    git clone git@github.com:my-org/my-repo.git .
  before_run: |             # Chạy TRƯỚC mỗi lần agent bắt đầu
    git pull origin main
  after_run: |              # Chạy SAU mỗi lần agent kết thúc
    echo "done"
  before_remove: |          # Chạy trước khi xóa workspace
    echo "cleaning up"

# ============================
# AGENT
# ============================
agent:
  max_concurrent_agents: 10     # Tối đa 10 agents song song
  max_turns: 20                 # Mỗi agent tối đa 20 lượt liên tiếp
  max_retry_backoff_ms: 300000  # Retry tối đa sau 5 phút
  max_concurrent_agents_by_state:
    in progress: 5              # Tối đa 5 ticket "In Progress"

# ============================
# CODEX
# ============================
codex:
  command: codex app-server     # Lệnh khởi động Codex
  approval_policy: never        # "never" = tự approve tất cả
  thread_sandbox: workspace-write   # Sandbox mode
  turn_timeout_ms: 3600000      # Timeout 1 tiếng mỗi turn
  stall_timeout_ms: 300000      # Coi là stalled sau 5 phút không hoạt động

# ============================
# SERVER (tùy chọn)
# ============================
server:
  port: 4000                    # Bật dashboard tại cổng 4000
```

### Template prompt (phần Markdown sau YAML)

Phần dưới `---` cuối cùng là **prompt template** được render bằng **Liquid**. Bạn có thể dùng các biến sau:

| Biến | Kiểu | Mô tả |
|------|------|-------|
| `{{ issue.identifier }}` | string | Mã ticket (ví dụ: `ABC-42`) |
| `{{ issue.title }}` | string | Tiêu đề ticket |
| `{{ issue.description }}` | string | Mô tả chi tiết |
| `{{ issue.state }}` | string | Trạng thái hiện tại |
| `{{ issue.labels }}` | list | Danh sách nhãn |
| `{{ issue.url }}` | string | URL của ticket |
| `{{ issue.priority }}` | integer | Độ ưu tiên (1=urgent, 4=low) |
| `{{ attempt }}` | integer hoặc null | Lần thử thứ mấy (null = lần đầu) |

**Ví dụ prompt với Liquid:**
```liquid
You are working on `{{ issue.identifier }}`: {{ issue.title }}

{% if attempt %}
This is retry attempt #{{ attempt }}. Resume from current state.
{% endif %}

Description: {{ issue.description }}

Labels: {% for label in issue.labels %}{{ label }} {% endfor %}
```

---

## 10. Câu hỏi thường gặp (FAQ)

### Q: Symphony có tốn phí không?

**A:** Symphony là open source (Apache 2.0) và miễn phí. Bạn chỉ tốn phí từ:
- **Linear**: theo gói của team bạn
- **Codex/OpenAI API**: theo token bạn dùng (Symphony có tracking token usage)

---

### Q: Symphony có an toàn không? Codex có thể truy cập file ngoài workspace không?

**A:** Symphony có safety invariant cứng: Codex **chỉ được phép** chạy trong thư mục workspace riêng của từng ticket (`workspace_path`). Trước khi launch, Symphony kiểm tra:
1. `cwd == workspace_path` (thư mục làm việc đúng workspace)
2. `workspace_path` phải nằm trong `workspace_root` (không escape ra ngoài)
3. Tên workspace chỉ dùng ký tự `[A-Za-z0-9._-]`

Tuy nhiên, repo vẫn là **engineering preview** — khuyến dùng trong môi trường trusted.

---

### Q: Chuyện gì xảy ra khi Codex bị crash hoặc timeout?

**A:** Symphony tự động retry với **exponential backoff**:
- Lần retry 1: sau 10 giây
- Lần retry 2: sau 20 giây
- Lần retry 3: sau 40 giây
- ...tối đa `max_retry_backoff_ms` (mặc định 5 phút)

---

### Q: Tôi có thể dùng Symphony với issue tracker khác (Jira, GitHub Issues...) không?

**A:** Phiên bản hiện tại chỉ hỗ trợ **Linear**. Tuy nhiên, `SPEC.md` là ngôn ngữ-agnostic và bạn có thể implement adapter cho tracker khác theo spec.

---

### Q: Một ticket có thể được xử lý nhiều lần không?

**A:** Có. Symphony theo dõi issue bằng state. Nếu sau khi agent kết thúc mà ticket vẫn còn ở `active_states`, Symphony sẽ schedule **continuation retry** (sau khoảng 1 giây) để tiếp tục. Quá trình này tiếp diễn cho đến khi ticket chuyển sang terminal state.

---

### Q: Nếu thay đổi WORKFLOW.md khi Symphony đang chạy thì sao?

**A:** Symphony **tự động reload** WORKFLOW.md khi file thay đổi (hot reload). Cấu hình mới được áp dụng cho các dispatch, retry, và agent launch tiếp theo — không cần restart, không ảnh hưởng agents đang chạy.

---

### Q: Symphony khác gì với chạy Codex thủ công?

**A:** Chạy Codex thủ công = bạn phải ngồi mở terminal, chạy từng lệnh, giám sát output. Symphony = bạn đặt ticket vào Linear rồi đi làm việc khác — Symphony tự nhặt, tự chạy, tự retry, tự báo cáo.

---

## 11. Xử lý lỗi thường gặp

### Lỗi: "missing_workflow_file"

**Nguyên nhân:** Symphony không tìm thấy `WORKFLOW.md` ở đường dẫn chỉ định.

**Cách xử lý:**
```bash
# Kiểm tra file có tồn tại không
ls -la ./WORKFLOW.md

# Chạy với đường dẫn rõ ràng
./bin/symphony /absolute/path/to/WORKFLOW.md
```

---

### Lỗi: "workflow_parse_error" hoặc "workflow_front_matter_not_a_map"

**Nguyên nhân:** YAML front matter trong `WORKFLOW.md` bị lỗi cú pháp.

**Cách xử lý:**
```bash
# Validate YAML online: https://yaml-online-parser.appspot.com/
# Hoặc dùng Python để check nhanh:
python3 -c "import yaml; yaml.safe_load(open('WORKFLOW.md').read().split('---')[1])"
```

Lỗi hay gặp: dùng tab thay vì space trong YAML, thiếu dấu nháy cho `project_slug`.

---

### Lỗi: "missing_tracker_api_key"

**Nguyên nhân:** `LINEAR_API_KEY` chưa được đặt.

**Cách xử lý:**
```bash
export LINEAR_API_KEY=lin_api_xxxxxxxxxxxxxxxx
# Kiểm tra:
echo $LINEAR_API_KEY

# Hoặc đặt trong WORKFLOW.md (không khuyến dùng vì bảo mật):
# api_key: lin_api_xxxxxxxxxxxxxxxx
```

---

### Lỗi: "codex_not_found" hoặc agent không start được

**Nguyên nhân:** `codex` CLI không có trong PATH, hoặc `codex.command` trong WORKFLOW.md sai.

**Cách xử lý:**
```bash
# Kiểm tra codex có trong PATH không
which codex
codex --version

# Nếu dùng path tuyệt đối:
# codex:
#   command: /usr/local/bin/codex app-server
```

---

### Lỗi: Workspace không được tạo / hook after_create thất bại

**Nguyên nhân:** Script trong `after_create` hook bị lỗi (ví dụ: git clone thất bại vì không có SSH key).

**Cách xử lý:**
```bash
# Test hook thủ công trong một thư mục trống
mkdir /tmp/test-workspace && cd /tmp/test-workspace
git clone git@github.com:my-org/my-repo.git .

# Nếu lỗi SSH:
ssh-add ~/.ssh/id_rsa
# hoặc dùng HTTPS thay SSH:
# git clone https://github.com/my-org/my-repo.git .
```

---

### Lỗi: Symphony build thất bại — dialyzer hoặc specs.check

**Nguyên nhân:** Khi phát triển Symphony, code mới thiếu `@spec` hoặc có type mismatch.

**Cách xử lý:**
```bash
cd elixir

# Chạy kiểm tra specs
mise exec -- mix specs.check

# Chạy dialyzer riêng
mise exec -- mix dialyzer

# Full validation
make all
```

---

## 12. Thuật ngữ

| Thuật ngữ | Giải thích |
|-----------|------------|
| **Symphony** | Dịch vụ tự động hóa orchestration — quản lý việc phân phối công việc cho AI agents |
| **Codex** | AI agent của OpenAI, Symphony dùng nó để thực thi công việc trong mỗi workspace |
| **Linear** | Công cụ quản lý dự án (issue tracker) mà Symphony đọc ticket từ đó |
| **Ticket / Issue** | Một đơn vị công việc trong Linear (ví dụ: "Fix bug #42") |
| **Workspace** | Thư mục riêng biệt được tạo ra cho mỗi ticket, nơi Codex làm việc |
| **WORKFLOW.md** | File cấu hình của Symphony: chứa cả YAML config và prompt template cho agent |
| **Poll Loop** | Vòng lặp chính của Symphony — cứ N giây lại kiểm tra Linear một lần |
| **Poll Tick** | Một lần chạy trong poll loop |
| **Orchestrator** | Thành phần trung tâm của Symphony, quản lý state, dispatch, retry |
| **Agent Runner** | Thành phần khởi chạy Codex cho từng ticket |
| **Dispatch** | Hành động phân công một ticket cho một agent (bắt đầu chạy) |
| **Reconciliation** | Kiểm tra lại trạng thái các agents đang chạy, dừng những cái không còn cần thiết |
| **Claimed** | Trạng thái khi Symphony đã "đặt chỗ" một ticket để tránh xử lý trùng lặp |
| **Exponential Backoff** | Chiến lược retry: mỗi lần thất bại, thời gian chờ tăng gấp đôi |
| **Hot Reload** | Tự động tải lại cấu hình khi file thay đổi, không cần restart |
| **Stall Detection** | Phát hiện agent không có hoạt động trong khoảng thời gian quá dài |
| **Hook** | Script shell chạy tại các thời điểm định sẵn (after_create, before_run...) |
| **Turn** | Một lượt làm việc của Codex — agent nhận prompt, xử lý, trả kết quả |
| **Session** | Một phiên làm việc của Codex, có thể gồm nhiều turns liên tiếp |
| **Thread ID / Turn ID** | ID định danh của session và turn trong Codex app-server protocol |
| **app-server mode** | Chế độ Codex chạy như server, Symphony giao tiếp qua stdio protocol |
| **Prompt Template** | Phần Markdown trong WORKFLOW.md, được render với dữ liệu của từng ticket |
| **Liquid** | Ngôn ngữ template dùng để render prompt (`{{ issue.title }}`, `{% if ... %}`) |
| **front matter** | Phần YAML nằm giữa `---` đầu file WORKFLOW.md |
| **active_states** | Danh sách trạng thái Linear mà Symphony sẽ nhận và xử lý |
| **terminal_states** | Danh sách trạng thái Linear mà Symphony sẽ dừng agent và cleanup workspace |
| **linear_graphql** | Tool client-side Symphony cung cấp cho Codex để gọi Linear GraphQL API |
| **Phoenix / LiveView** | Framework Elixir dùng để build dashboard web realtime |
| **OTP / BEAM** | Nền tảng Erlang — Symphony dùng vì khả năng supervise long-running processes tốt |
| **mise** | Công cụ quản lý phiên bản ngôn ngữ lập trình (thay thế asdf, rbenv, nvm...) |
| **ExUnit** | Framework test của Elixir |
| **Dialyzer** | Công cụ kiểm tra kiểu tĩnh (static type checker) cho Elixir/Erlang |

---

*Tài liệu này được tạo cho [Symphony](https://github.com/openai/symphony) — bản preview kỹ thuật của OpenAI.*
*License: Apache 2.0*
