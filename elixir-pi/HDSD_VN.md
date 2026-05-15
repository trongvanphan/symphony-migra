# Symphony Pi — Hướng Dẫn Sử Dụng (Tiếng Việt)

> **Dịch vụ điều phối AI tự động** — Tự động lấy task từ Linear, tạo workspace riêng biệt, và chạy `pi-coding-agent` để hoàn thành task.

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
9. [Câu hỏi thường gặp (FAQ)](#9-câu-hỏi-thường-gặp-faq)
10. [Xử lý lỗi thường gặp](#10-xử-lý-lỗi-thường-gặp)
11. [Thuật ngữ](#11-thuật-ngữ)

---

## 1. Giới thiệu

### Symphony Pi là gì?

**Symphony Pi** là một dịch vụ điều phối (**orchestration service**) chạy liên tục, tự động:

1. Lấy task từ Linear (công cụ quản lý project)
2. Tạo workspace riêng biệt cho mỗi task
3. Chạy **pi-coding-agent** (AI lập trình viên) để tự động viết code
4. Gửi kết quả qua review cho con người

Symphony Pi được xây dựng bằng **Elixir/OTP** — nền tảng rất mạnh cho các hệ thống chạy lâu dài và chịu lỗi cao.

### Vấn đề mà Symphony Pi giải quyết

Khi bạn có nhiều task trên Linear cần AI xử lý, bạn không muốn phải:
- Chạy từng task thủ công
- Theo dõi tiến trình từng cái một
- Lo lắng về việc AI bị treo hay lỗi

Symphony Pi giải quyết tất cả bằng cách **tự động hóa toàn bộ quy trình** — từ lúc lấy task đến khi code sẵn sàng cho con người review.

### Ai nên sử dụng?

- **Developer / Tech Lead** — muốn tự động hóa quy trình phát triển với AI agent
- **DevOps** — cần chạy AI agent như một dịch vụ dài hạn, có giám sát
- **Team có dùng Linear** — muốn AI tự động xử lý task từ Linear

> ⚠️ Symphony Pi là phần mềm **prototype** dùng để đánh giá. Khuyến nghị xây dựng phiên bản riêng dựa trên `SPEC.md` khi dùng trong production.

---

## 2. Điều kiện tiên quyết

### Bắt buộc (Required)

| Tool | Phiên bản | Mục đích | Cách kiểm tra |
|------|-----------|----------|---------------|
| **git** | bất kỳ | Quản lý source code | `git --version` |
| **pi** (pi-coding-agent) | >= 0.65.2 (khuyến nghị) | AI agent runtime | `pi --version` |
| **Linear API Key** | — | Xác thực với Linear | Kiểm tra trong `WORKFLOW.md` hoặc `.env` |

> **Tại sao cần `pi >= 0.65.2`?** Phiên bản này hỗ trợ đầy đủ RPC/session behavior, extension/runtime, và session stats reporting mà Symphony Pi sử dụng.

### Khuyến dùng (Recommended)

| Tool | Phiên bản | Mục đích | Cách kiểm tra |
|------|-----------|----------|---------------|
| **Elixir** | 1.19.5 | Chạy từ source code | `elixir --version` |
| **Erlang/OTP** | 28 | Runtime cho Elixir | `erl -version` |
| **mise** | bất kỳ | Quản lý phiên bản Elixir/Erlang | `mise --version` |

### Chỉ dành cho developer (phát triển Symphony Pi)

| Tool | Phiên bản | Mục đích | Cách kiểm tra |
|------|-----------|----------|---------------|
| **Elixir** | 1.19.5 (OTP 28) | Build từ source | `elixir --version` |
| **mise** | bất kỳ | Quản lý phiên bản | `mise --version` |

### Kiểm tra nhanh tất cả

```bash
# Kiểm tra các tool bắt buộc
git --version && pi --version

# Nếu chạy từ source
mise exec -- elixir --version
```

### Hướng dẫn cài đặt từng tool

**pi (pi-coding-agent):**
```bash
# Theo hướng dẫn cài đặt chính thức từ pi
# Xác nhận sau khi cài:
pi --version
```

**mise (macOS):**
```bash
brew install mise
```

**mise (Linux):**
```bash
curl https://mise.run | sh
```

**Elixir qua mise:**
```bash
mise trust
mise install
```

---

## 3. Các tính năng nổi bật

| # | Tính năng | Mô tả | Lợi ích |
|---|-----------|-------|---------|
| 1 | **Tự động lấy task từ Linear** | Polling liên tục, phát hiện task mới ở trạng thái `Todo` | Không cần can thiệp thủ công |
| 2 | **Workspace riêng biệt cho mỗi issue** | Mỗi task có thư mục riêng, clone từ repo gốc | Không xung đột giữa các task |
| 3 | **Chạy AI agent (pi) tự động** | Gửi prompt đến pi-coding-agent trong RPC mode | AI tự viết code, test, tạo PR |
| 4 | **Tiếp tục từ lần chạy trước** | Nếu task vẫn đang active, tự động tiếp tục (continuation turns) | Không mất tiến trình đã làm |
| 5 | **Auto Review (tùy chọn)** | Chạy review nội bộ bằng AI trước khi gửi cho con người | Chất lượng code tốt hơn |
| 6 | **Dashboard web** | Giao diện giám sát tại `http://127.0.0.1:4050` | Theo dõi tiến trình trực quan |
| 7 | **SSH Worker** | Chạy agent trên máy từ xa qua SSH | Tận dụng nhiều máy chủ |
| 8 | **Safety Policy mặc định** | Chặn lệnh nguy hiểm, chặn ghi ngoài workspace | Bảo vệ hệ thống khi chạy tự động |
| 9 | **Hot reload WORKFLOW.md** | Tự động tải lại cấu hình khi file thay đổi | Không cần restart service |
| 10 | **Linear GraphQL Tool** | AI agent có thể tương tác trực tiếp với Linear trong lúc chạy | Agent tự cập nhật status, comment |

---

## 4. Cách hoạt động

### 4.1 Tổng quan kiến trúc

```
┌──────────────┐         ┌──────────────────────┐         ┌─────────────────┐
│   Linear     │◀───────▶│   Symphony Pi        │◀───────▶│  pi-coding-agent│
│   (Tracker)  │  GraphQL │   (Orchestrator)     │  RPC    │  (AI Agent)     │
│              │         │                      │  JSONL  │                 │
│  - Issues    │         │  - Polling Loop      │         │  - Viết code    │
│  - Status    │         │  - Dispatch          │         │  - Chạy test    │
│  - Comments  │         │  - Reconciliation    │         │  - Tạo PR       │
│  - Projects  │         │  - Retry/Backoff     │         │  - Comment      │
└──────────────┘         │  - Dashboard         │         └─────────────────┘
                         │  - Tool Bridge       │
                         └──────┬───────────────┘
                                │
                    ┌───────────┼───────────┐
                    ▼           ▼           ▼
              ┌──────────┐ ┌──────────┐ ┌──────────┐
              │Workspace │ │Workspace │ │Workspace │
              │ Issue-1  │ │ Issue-2  │ │ Issue-N  │
              │ (clone)  │ │ (clone)  │ │ (clone)  │
              └──────────┘ └──────────┘ └──────────┘
```

### 4.2 Quy trình hoạt động chính (Workflow)

```
Linear Issue ở trạng thái "Todo"
            │
            ▼
    ┌───────────────────┐
    │ 1. Polling Loop   │  ← Poll mỗi 30 giây (mặc định)
    │    phát hiện      │
    │    task mới       │
    └───────┬───────────┘
            │
            ▼
    ┌───────────────────┐
    │ 2. Kiểm tra       │  ← Kiểm tra giới hạn concurrent agents
    │    eligibility    │  ← Kiểm tra blockers
    └───────┬───────────┘
            │
            ▼
    ┌───────────────────┐
    │ 3. Tạo Workspace  │  ← Thư mục riêng + git clone
    │    cho issue      │  ← Chạy after_create hook
    └───────┬───────────┘
            │
            ▼
    ┌───────────────────┐
    │ 4. Khởi động Pi   │  ← pi --mode rpc
    │    trong RPC mode │  ← Gửi workflow prompt
    └───────┬───────────┘
            │
            ▼
    ┌───────────────────┐
    │ 5. Pi tự động     │  ← Viết code, chạy test, tạo PR
    │    thực hiện task │  ← Cập nhật Linear workpad
    └───────┬───────────┘
            │
            ▼
    ┌───────────────────┐
    │ 6. Hoàn thành     │  ← Di chuyển issue sang "Human Review"
    │    hoặc tiếp tục  │     hoặc gửi tiếp prompt nếu vẫn active
    └───────┬───────────┘
            │
            ▼
    Con người review → Merging → Done
```

### 4.3 So sánh hai chế độ chạy

```
┌──────── Standard Flow (mặc định) ────────────────────────────────┐
│                                                                   │
│  Todo → In Progress → Rework → Human Review → Merging → Done    │
│                                                                   │
│  Agent tự làm → Gửi thẳng cho con người review                  │
└───────────────────────────────────────────────────────────────────┘

┌──────── Auto Review Flow (bật auto_review) ─────────────────────┐
│                                                                   │
│  Todo → In Progress → Rework → Agent Review → Human Review →    │
│  → Merging → Done                                                │
│                                                                   │
│  Agent tự làm → AI review nội bộ → Gửi cho con người review    │
└───────────────────────────────────────────────────────────────────┘
```

### 4.4 Tool Bridge Architecture

```
┌─────────────────────┐        HTTP         ┌─────────────────┐
│  Pi Extension       │────────────────────▶│  Elixir         │
│  (linear_graphql)   │   localhost:port    │  Tool Bridge    │
│                     │                     │                 │
│  Chạy trong         │◀────────────────────│  Chứa Linear    │
│  workspace của issue │   GraphQL response  │  credentials    │
└─────────────────────┘                     └────────┬────────┘
                                                     │
                                                     ▼
                                            ┌─────────────────┐
                                            │  Linear API     │
                                            │  (api.linear.app│
                                            │   /graphql)     │
                                            └─────────────────┘
```

**Lợi ích của kiến trúc này:**
- Elixir giữ Linear credentials ở một nơi duy nhất
- Extension TypeScript không cần duplicate logic
- Hoạt động với cả local và SSH worker

### 4.5 Event Flow (sự kiện từ Pi)

```
Pi RPC Events                    Symphony Pi Events
─────────────────                ──────────────────
agent_start           ──────▶    :session_started
agent_end             ──────▶    :turn_completed
message_start/update  ──────▶    :notification
turn_start/end        ──────▶    :notification
tool_execution_*      ──────▶    :notification
auto_retry_end (fail) ─────▶    :turn_ended_with_error
auto_compaction_*     ──────▶    :notification
extension_error       ──────▶    :notification
```

---

## 5. Demo

### Demo 1: Cài đặt và Setup nhanh

```bash
# Cài đặt Symphony Pi (không cần Elixir)
curl -fsSL https://raw.githubusercontent.com/dzmbs/symphony-pi/main/install.sh | sh

# Setup cho repo của bạn
symphony-pi setup /path/to/your-repo
```

**Kết quả:** Setup wizard sẽ:
- Kiểm tra git repo và `origin`
- Yêu cầu nhập `LINEAR_API_KEY` (nếu chưa có)
- Kiểm tra `pi` đã cài + detect version
- Lấy danh sách model từ Pi local
- Chọn Linear project (tự động hoặc thủ công)
- Chọn implementation model và review model
- Kiểm tra provider đã authenticate cho model đã chọn
- Cài Symphony Pi skills vào repo
- Tạo file `WORKFLOW.md` hoàn chỉnh
- Tạo file `AGENTS.md` (nếu chưa có)
- In ra lệnh để bắt đầu chạy

### Demo 2: Khởi động dịch vụ

```bash
symphony-pi /path/to/your-repo/WORKFLOW.md \
  --i-understand-that-this-will-be-running-without-the-usual-guardrails \
  --port 4050
```

**Kết quả:**
- Symphony Pi bắt đầu polling Linear
- Dashboard web chạy tại `http://127.0.0.1:4050`
- JSON API tại `http://127.0.0.1:4050/api/v1/state`

### Demo 3: Chạy với Auto Review

```bash
symphony-pi /path/to/WORKFLOW.md \
  --i-understand-that-this-will-be-running-without-the-usual-guardrails \
  --port 4050 \
  --auto-review \
  --review-model openai/gpt-5.4
```

**Kết quả:**
- AI agent thực hiện task
- Khi xong, tự chạy review bằng model khác
- Review verdict được đăng lên Linear
- Issue chuyển sang `Human Review` cho con người quyết định

### Demo 4: Override model cho thử nghiệm

```bash
symphony-pi /path/to/WORKFLOW.md \
  --i-understand-that-this-will-be-running-without-the-usual-guardrails \
  --pi-model anthropic/claude-opus-4-6 \
  --pi-thinking high
```

**Kết quả:**
- Chạy task với model mạnh hơn cho lần này
- Không thay đổi `WORKFLOW.md` vĩnh viễn

### Demo 5: File WORKFLOW.md mẫu

```yaml
---
tracker:
  kind: linear
  project_slug: "my-project-slug"
workspace:
  root: ~/code/workspaces
hooks:
  after_create: |
    git clone --depth 1 "$SOURCE_REPO_URL" .
agent:
  max_concurrent_agents: 10
  max_turns: 20
agent_runtime:
  backend: pi
pi:
  command: pi
  model: anthropic/claude-sonnet-4-5
  thinking: high
---

You are working on a Linear issue {{ issue.identifier }}.

Title: {{ issue.title }}
Body: {{ issue.description }}
```

---

## 6. Hướng dẫn cài đặt

### 6.1 Cài đặt qua script (khuyến nghị cho người dùng)

**Cách đơn giản nhất — không cần cài Elixir:**

```bash
curl -fsSL https://raw.githubusercontent.com/dzmbs/symphony-pi/main/install.sh | sh
```

**Pin phiên bản cụ thể:**

```bash
export SYMPHONY_PI_VERSION=v0.1.0
curl -fsSL https://raw.githubusercontent.com/dzmbs/symphony-pi/main/install.sh | sh
```

**Xác nhận cài đặt:**

```bash
symphony-pi
# Sẽ hiển thị usage message nếu không truyền tham số
```

Script tải bản release đã đóng gói kèm Erlang runtime, nên bạn **không cần** cài Elixir/Erlang riêng.

### 6.2 Cài đặt từ source (cho developer)

```bash
git clone https://github.com/dzmbs/symphony-pi
cd symphony-pi
mise trust
mise install
mise exec -- elixir --version    # Xác nhận: Elixir 1.19.5, OTP 28
mise exec -- mix setup           # Cài dependencies
mise exec -- mix build           # Build escript
mise exec -- mix install_cli     # Cài CLI vào PATH
```

**Hoặc chạy trực tiếp không cần install:**

```bash
mise exec -- ./bin/symphony-pi ./WORKFLOW.md \
  --i-understand-that-this-will-be-running-without-the-usual-guardrails
```

**Xác nhận:**

```bash
symphony-pi
# hoặc kiểm tra vị trí:
which symphony-pi
```

### 6.3 Cài Pi Skills vào repo khác

```bash
cd /path/to/your-repo
pi install -l git:github.com/dzmbs/symphony-pi
```

Lệnh này cài bộ skills của Symphony Pi vào project của bạn, bao gồm:
- `symphony-readiness` — cải thiện khả năng đọc repo cho AI agent
- `linear-ticket` — chuyển ý tưởng thành Linear issue thân thiện với Symphony
- `linear`, `pull`, `push`, `commit`, `land` — các task orchestration phổ biến
- `debug` — hỗ trợ gỡ lỗi khi chạy Symphony
- `symphony-pi-setup` — guided onboarding cho repo khác

---

## 7. Hướng dẫn sử dụng

### 7.1 Lệnh `symphony-pi setup` — Onboarding

```bash
symphony-pi setup /path/to/your-repo
```

Setup wizard thực hiện các bước sau:

| Bước | Mô tả |
|------|-------|
| 1 | Kiểm tra target path là git repo có `origin` |
| 2 | Yêu cầu `LINEAR_API_KEY` nếu chưa có |
| 3 | Kiểm tra `pi` đã cài + detect version |
| 4 | Lấy danh sách model từ Pi local |
| 5 | Chọn Linear project (tự động hoặc thủ công) |
| 6 | Chọn implementation model, review model (nếu bật auto-review) |
| 7 | Kiểm tra Pi provider đã authenticate cho model đã chọn |
| 8 | Kiểm tra Linear states phù hợp với workflow mode |
| 9 | Cài Symphony Pi skills vào repo |
| 10 | Tạo `WORKFLOW.md` |
| 11 | Tùy chọn tạo `AGENTS.md` |

### 7.2 Lệnh `symphony-pi` — Chạy dịch vụ

```bash
symphony-pi [WORKFLOW.md path hoặc repo path] [options]
```

> **Mẹo:** Bạn có thể truyền đường dẫn **thư mục repo** thay vì file `WORKFLOW.md`. Symphony Pi sẽ tự tìm `WORKFLOW.md` trong thư mục đó. Nếu không tìm thấy, sẽ yêu cầu chạy `setup` trước.

**Các option:**

| Flag | Mô tả | Ví dụ |
|------|-------|-------|
| `--i-understand-that-this-will-be-running-without-the-usual-guardrails` | **Bắt buộc** — xác nhận bạn hiểu Pi sẽ chạy tự động không có guardrails và đây là prototype không phải sản phẩm hỗ trợ chính thức | (luôn cần có) |
| `--port <port>` | Bật dashboard web + JSON API | `--port 4050` |
| `--logs-root <path>` | Thay đổi thư mục ghi log | `--logs-root /tmp/logs` |
| `--pi-model <model>` | Override `pi.model` cho lần chạy này | `--pi-model anthropic/claude-opus-4-6` |
| `--pi-thinking <level>` | Override `pi.thinking` cho lần chạy này | `--pi-thinking high` |
| `--auto-review` | Bật auto review cho lần chạy này | `--auto-review` |
| `--no-auto-review` | Tắt auto review cho lần chạy này | `--no-auto-review` |
| `--review-model <model>` | Override `auto_review.model` | `--review-model openai/gpt-5.4` |
| `--review-thinking <level>` | Override `auto_review.thinking` | `--review-thinking medium` |

### 7.3 Cấu hình WORKFLOW.md

File `WORKFLOW.md` gồm 2 phần:
- **YAML front matter** (giữa `---`): cấu hình
- **Markdown body**: prompt template gửi cho AI agent

**Các khóa cấu hình chính:**

| Khóa | Mô tả | Mặc định |
|------|-------|----------|
| `tracker.kind` | Loại tracker | `linear` |
| `tracker.project_slug` | Slug của Linear project | — (bắt buộc) |
| `tracker.api_key` | Linear API key, có dùng `$LINEAR_API_KEY` | Đọc từ env |
| `tracker.assignee` | Lọc issue theo assignee | — |
| `tracker.active_states` | Các trạng thái được coi là active | `["Todo", "In Progress"]` |
| `tracker.terminal_states` | Các trạng thái kết thúc | `["Closed", "Cancelled", "Canceled", "Duplicate", "Done"]` |
| `polling.interval_ms` | Khoảng thời gian poll (ms) | `30000` (30 giây) |
| `workspace.root` | Thư mục chứa tất cả workspace | `/tmp/symphony_workspaces` |
| `hooks.after_create` | Lệnh chạy khi tạo workspace mới | — |
| `hooks.before_run` | Lệnh chạy trước mỗi lần chạy agent | — |
| `hooks.after_run` | Lệnh chạy sau mỗi lần chạy agent | — |
| `hooks.before_remove` | Lệnh chạy trước khi xóa workspace | — |
| `hooks.timeout_ms` | Timeout cho hook commands (ms) | `60000` (1 phút) |
| `agent.max_concurrent_agents` | Số agent chạy đồng thời tối đa | `10` |
| `agent.max_turns` | Số turn tối đa mỗi lần chạy agent | `20` |
| `agent.max_retry_backoff_ms` | Backoff tối đa khi retry (ms) | `300000` (5 phút) |
| `agent.max_concurrent_agents_by_state` | Giới hạn concurrent agents theo từng state | `{}` (không giới hạn riêng) |
| `agent_runtime.backend` | Agent backend | `pi` |
| `pi.command` | Lệnh gọi pi | `pi` |
| `pi.model` | Model AI sử dụng | — |
| `pi.thinking` | Mức reasoning | — |
| `pi.session_subdir` | Đường dẫn session storage tương đối | `.symphony-pi/session` |
| `pi.extension_dir` | Override thư mục extension | — |
| `pi.turn_timeout_ms` | Timeout cho 1 turn (ms) | `3600000` (1 giờ) |
| `pi.read_timeout_ms` | Timeout cho startup RPC response (ms) | `5000` (5 giây) |
| `pi.stall_timeout_ms` | Threshold phát hiện treo (ms) | `300000` (5 phút) |
| `auto_review.enabled` | Bật review tự động | `false` |
| `auto_review.model` | Model cho auto review | — |
| `auto_review.thinking` | Thinking level cho auto review | — |
| `auto_review.fresh_session` | Dùng session mới cho review | `true` |
| `auto_review.max_rework_passes` | Số lần review tối đa khi có rework | `1` |
| `server.port` | Port cho dashboard/API | — (tắt) |
| `server.host` | Host bind cho dashboard | `127.0.0.1` |
| `observability.dashboard_enabled` | Bật dashboard LiveView | `true` |
| `observability.refresh_ms` | Interval refresh dashboard (ms) | `1000` |
| `worker.ssh_hosts` | Danh sách SSH host | `[]` (local) |
| `worker.max_concurrent_agents_per_host` | Giới hạn agent trên mỗi SSH host | — (không giới hạn) |

### 7.4 Cấu hình Linear States

Bạn cần tạo các trạng thái (states) sau trong Linear (Team Settings → Workflow):

**Standard flow (không auto-review):**

```
Todo → In Progress → Rework → Human Review → Merging → Done
```

**Auto-review flow:**

```
Todo → In Progress → Rework → Agent Review → Human Review → Merging → Done
```

> **Lưu ý:** `Closed`, `Cancelled`, `Canceled`, `Duplicate` luôn được coi là terminal states.

### 7.5 Biến môi trường

| Biến | Mục đích | Bắt buộc? |
|------|----------|-----------|
| `LINEAR_API_KEY` | Xác thực với Linear API | Có |
| `LINEAR_ASSIGNEE` | Lọc issue theo assignee (dùng `$LINEAR_ASSIGNEE` trong YAML) | Không |
| `SYMPHONY_PI_DISABLE_SAFETY` | Tắt safety policy khi = `1` | Không |
| `SYMPHONY_PI_VERSION` | Pin phiên bản khi cài | Không |
| `SYMPHONY_PI_INSTALL_DIR` | Thư mục cài đặt | Không |
| `SYMPHONY_PI_BIN_DIR` | Thư mục binary | Không |
| `SYMPHONY_WORKSPACE_ROOT` | Workspace root (dùng `$VAR` trong YAML) | Không |

**Biến môi trường tự động inject vào hooks:**

| Biến | Mô tả |
|------|-------|
| `SOURCE_REPO_URL` | URL origin của target repo (giữ nguyên SSH hoặc HTTPS) |
| `SOURCE_REPO_SSH_URL` | Dạng SSH của URL (nếu chuyển được) |
| `SOURCE_REPO_HTTPS_URL` | Dạng HTTPS của URL (nếu chuyển được) |

**Tự động load `.env`:** Symphony Pi tự động load file `.env` từ:
1. Thư mục chứa `WORKFLOW.md` đang hoạt động
2. Thư mục current working directory

Giá trị load từ `.env` chỉ điền vào biến **chưa được set** — không ghi đè giá trị đã có trong shell.

### 7.6 Dashboard Web

Khi bật `--port`, bạn có thể truy cập:

| URL | Mô tả |
|-----|-------|
| `http://127.0.0.1:4050/` | Dashboard LiveView — xem tất cả issue đang xử lý |
| `http://127.0.0.1:4050/api/v1/state` | JSON API — trạng thái toàn bộ hệ thống |
| `http://127.0.0.1:4050/api/v1/<issue_id>` | JSON API — chi tiết một issue |
| `http://127.0.0.1:4050/api/v1/refresh` | JSON API — trigger refresh |

### 7.7 Workspace Lifecycle Hooks

Symphony Pi hỗ trợ 4 hook trong vòng đời workspace:

| Hook | Khi chạy | Dùng cho |
|------|----------|----------|
| `hooks.after_create` | Sau khi tạo workspace mới | `git clone`, cài dependencies |
| `hooks.before_run` | Trước mỗi lần chạy agent | Chuẩn bị môi trường, set biến |
| `hooks.after_run` | Sau mỗi lần chạy agent | Cleanup tạm, thu thập log |
| `hooks.before_remove` | Trước khi xóa workspace | Backup, cleanup tài nguyên |

**Mỗi hook tự động nhận các biến môi trường:**
- `SOURCE_REPO_URL` — URL origin của target repo
- `SOURCE_REPO_SSH_URL` — Dạng SSH (nếu có)
- `SOURCE_REPO_HTTPS_URL` — Dạng HTTPS (nếu có)

### 7.8 SSH Worker

Để chạy agent trên máy từ xa, thêm cấu hình vào `WORKFLOW.md`:

```yaml
worker:
  ssh_hosts:
    - user@remote-host-1
    - user@remote-host-2
  max_concurrent_agents_per_host: 5
```

**Yêu cầu:**
- SSH key-based auth đã được cấu hình
- `pi` đã cài trên remote host
- Remote host có quyền ghi vào workspace directory

---

## 8. Cấu trúc thư mục dự án

### 8.1 Cấu trúc source code

```
symphony-pi/
├── bin/
│   └── symphony-pi              # CLI executable (escript)
├── config/
│   └── config.exs               # Cấu hình Elixir runtime
├── docs/
│   └── logging.md               # Hướng dẫn logging convention
├── lib/
│   ├── mix/tasks/               # Mix tasks tùy chỉnh
│   ├── symphony_elixir/
│   │   ├── cli.ex               # CLI entry point — xử lý args, flags
│   │   ├── config.ex            # Đọc và validate cấu hình
│   │   ├── config/schema.ex     # Schema cho WORKFLOW.md (Ecto)
│   │   ├── orchestrator.ex      # Loop chính — poll, dispatch, retry
│   │   ├── agent_runner.ex      # Chạy agent trong workspace
│   │   ├── agent_backend.ex     # Behavior cho agent backend
│   │   ├── auto_review.ex       # Logic auto review
│   │   ├── workflow.ex          # Parse WORKFLOW.md
│   │   ├── workflow_store.ex    # Dynamic reload workflow
│   │   ├── workspace.ex         # Tạo/xóa workspace
│   │   ├── tracker.ex           # Tracker behavior
│   │   ├── setup.ex             # Interactive setup wizard
│   │   ├── ssh.ex               # SSH worker support
│   │   ├── path_safety.ex       # Kiểm tra path an toàn
│   │   ├── log_file.ex          # Ghi log file
│   │   ├── status_dashboard.ex  # Dashboard data
│   │   ├── http_server.ex       # Phoenix HTTP server
│   │   ├── prompt_builder.ex    # Xây dựng prompt từ template
│   │   ├── specs_check.ex       # Mix task kiểm tra @spec
│   │   ├── config/              # Config schema modules
│   │   ├── linear/
│   │   │   ├── client.ex        # Linear GraphQL client
│   │   │   ├── adapter.ex       # Linear adapter
│   │   │   └── issue.ex         # Issue data structure
│   │   ├── pi/
│   │   │   ├── rpc_backend.ex   # Pi RPC backend implementation
│   │   │   ├── rpc_client.ex    # Giao tiếp JSONL với Pi
│   │   │   ├── event_normalizer.ex # Chuẩn hóa Pi events
│   │   │   ├── tool_bridge.ex   # HTTP bridge cho extension
│   │   │   └── preflight.ex     # Preflight validation
│   │   └── tracker/
│   │       └── memory.ex        # In-memory tracker (test)
│   └── symphony_elixir_web/     # Phoenix LiveView + API
│       ├── endpoint.ex          # Phoenix endpoint
│       ├── router.ex            # Routes definition
│       ├── live/                # LiveView components
│       ├── controllers/         # API controllers
│       └── components/          # UI components
├── priv/
│   ├── pi/extensions/symphony/  # Bundled extension cho runtime
│   └── static/                  # Static assets cho dashboard
├── test/                        # ExUnit tests
├── .pi/
│   ├── skills/                  # Pi skills (có install vào repo khác)
│   │   ├── commit/
│   │   ├── debug/
│   │   ├── land/
│   │   ├── linear/
│   │   ├── linear-ticket/
│   │   ├── pull/
│   │   ├── push/
│   │   ├── symphony-pi-setup/
│   │   └── symphony-readiness/
│   └── extensions/
│       └── symphony/            # Development copy của extension
├── AGENTS.md                    # Hướng dẫn cho AI agent
├── SPEC.md                      # Service specification
├── WORKFLOW.md                  # Workflow contract mẫu
├── package.json                 # Pi package manifest
├── mix.exs                      # Elixir project config
├── mise.toml                    # Phiên bản Elixir/Erlang
├── Makefile                     # Build, test, lint targets
└── install.sh                   # Release installer script
```

### 8.2 Output structure (workspace của người dùng)

Khi Symphony Pi chạy, nó tạo workspace theo cấu trúc:

```
<workspace.root>/                    # VD: ~/code/symphony-workspaces/
├── <PROJECT-KEY>-<ISSUE-NUMBER>/    # VD: MYPROJ-42/
│   ├── .git/                        # Clone từ source repo
│   ├── (source code files...)
│   └── (branch cho issue này)
├── .symphony-pi/                    # Session sidecar (bên ngoài workspace)
│   └── <PROJECT-KEY>-<ISSUE-NUMBER>/
│       └── session/                 # Pi session persistence
├── <PROJECT-KEY>-<ISSUE-NUMBER>/
│   └── ...
└── ...
```

> **Lưu ý:** Session data được lưu ở thư mục **sidecar** bên cạnh workspace, không nằm trong bản clone repo. Điều này giúp target repo không cần thêm `.symphony-pi/` vào `.gitignore`.

---

## 9. Câu hỏi thường gặp (FAQ)

### Q: Symphony Pi là gì? Nó khác gì so với dùng pi trực tiếp?

**A:** Pi là AI coding agent chạy từng lần. Symphony Pi là **dịch vụ điều phối** chạy liên tục — nó tự động lấy task từ Linear, tạo workspace, chạy Pi, theo dõi tiến trình, và xử lý retry. Bạn không cần chạy Pi thủ công cho từng task.

### Q: Tôi có cần biết Elixir để sử dụng không?

**A:** **Không.** Nếu cài qua `install.sh`, bản release đã kèm Erlang runtime. Bạn chỉ cần `git` và `pi`. Chỉ khi muốn phát triển Symphony Pi thì mới cần Elixir.

### Q: Chi phí chạy Symphony Pi là bao nhiêu?

**A:** Symphony Pi bản thân nó miễn phí (Apache 2.0). Chi phí chính đến từ:
- **Linear API** — miễn phí cho team nhỏ, trả phí cho team lớn
- **Pi/AI model** — chi phí theo usage của model bạn chọn (Claude, GPT, etc.)

### Q: Bao nhiêu agent có thể chạy cùng lúc?

**A:** Mặc định là **10 agent** đồng thời. Thay đổi qua `agent.max_concurrent_agents` trong `WORKFLOW.md`. Bạn cũng có thể set giới hạn riêng cho từng state qua `agent.max_concurrent_agents_by_state`.

### Q: Điều gì xảy ra nếu Pi bị treo?

**A:** Symphony Pi có cơ chế **stall detection** (mặc định 5 phút) và **turn timeout** (mặc định 1 giờ). Khi phát hiện treo, nó sẽ retry với exponential backoff.

### Q: Có an toàn khi chạy không có guardrails?

**A:** "Không có guardrails" trong ngữ cảnh này nghĩa là Pi chạy **tự động, không có con người giám sát trực tiếp**. Symphony Pi vẫn có **safety policy mặc định**: chặn lệnh nguy hiểm (`rm -rf`, `sudo`,...), chặn ghi ngoài workspace, chặn truy cập file nhạy cảm (`.env`, `~/.ssh`,...). Tuy nhiên, đây là **prototype** không phải sản phẩm hỗ trợ chính thức — flag xác nhận nhắc bạn cân nhắc trước khi dùng.

### Q: Tôi có thể dùng model nào?

**A:** Bất kỳ model nào Pi hỗ trợ: Anthropic Claude, OpenAI GPT, Google Gemini, và nhiều provider khác. Xem danh sách đầy đủ bằng `pi` trên máy của bạn.

### Q: Linear API Key lấy ở đâu?

**A:** Linear → Settings → Security & access → Personal API keys → Create new key. Key cần quyền đọc/ghi issues và comments.

### Q: Có thể chạy trên máy ảo / VPS không?

**A:** Có. Symphony Pi hỗ trợ cả **local worker** và **SSH worker**. Bạn có thể chạy orchestrator trên máy local và agent trên VPS qua SSH.

### Q: Tại sao dùng Elixir?

**A:** Elixir chạy trên Erlang/OTP — nền tảng rất mạnh cho hệ thống chạy lâu dài, chịu lỗi, và có thể hot reload code mà không dừng agent đang chạy.

---

## 10. Xử lý lỗi thường gặp

### Lỗi: "Missing WORKFLOW.md"

**Nguyên nhân:** Chưa chạy `symphony-pi setup` cho repo.

**Cách xử lý:**
```bash
symphony-pi setup /path/to/your-repo
```

### Lỗi: "LINEAR_API_KEY is required"

**Nguyên nhân:** Chưa set biến môi trường `LINEAR_API_KEY`.

**Cách xử lý:**
```bash
# Cách 1: Export trực tiếp
export LINEAR_API_KEY=lin_api_xxxxxxxx

# Cách 2: Thêm vào .env trong repo (tự động load)
echo 'LINEAR_API_KEY=lin_api_xxxxxxxx' >> /path/to/your-repo/.env

# Cách 3: Chạy setup lại (sẽ hỏi nhập key)
symphony-pi setup /path/to/your-repo
```

### Lỗi: "`pi` must be on PATH"

**Nguyên nhân:** pi-coding-agent chưa được cài đặt.

**Cách xử lý:**
```bash
# Cài pi theo hướng dẫn chính thức
# Xác nhận:
pi --version
```

### Lỗi: "Invalid WORKFLOW.md config: missing_linear_project_slug"

**Nguyên nhân:** `tracker.project_slug` thiếu hoặc sai trong `WORKFLOW.md`.

**Cách xử lý:** Mở `WORKFLOW.md` và kiểm tra `tracker.project_slug` khớp với slug trong Linear:
```yaml
tracker:
  kind: linear
  project_slug: "your-exact-project-slug"
```

### Lỗi: "Agent Review state not found in Linear team workflow"

**Nguyên nhân:** Bật auto-review nhưng chưa tạo state `Agent Review` trong Linear.

**Cách xử lý:**
1. Mở Linear → Team Settings → Workflow
2. Thêm state `Agent Review` (giữa `Rework` và `Human Review`)
3. Chạy lại Symphony Pi

### Lỗi: Pi session hết context window

**Nguyên nhân:** Task quá lớn, AI agent sử dụng hết context window.

**Cách xử lý:**
- Giảm phạm vi task (chia nhỏ issue)
- Tăng `agent.max_turns` trong `WORKFLOW.md`
- Chạy `--auto-review` để có review sớm hơn

---

## 11. Thuật ngữ

| Thuật ngữ | Giải thích |
|-----------|------------|
| **Symphony Pi** | Dịch vụ điều phối chính — poll Linear, tạo workspace, chạy Pi |
| **pi / pi-coding-agent** | AI coding agent — viết code, chạy test, tạo PR |
| **Orchestrator** | Thành phần chính quản lý vòng đời — poll, dispatch, retry |
| **Linear** | Công cụ quản lý project (như Jira) — nơi tạo và theo dõi task |
| **Issue** | Một task/ticket trên Linear |
| **Workspace** | Thư mục riêng biệt cho mỗi issue — chứa bản clone của source repo |
| **RPC Mode** | Chế độ Pi giao tiếp qua JSONL trên stdin/stdout (không phải interactive) |
| **Tool Bridge** | HTTP endpoint nội bộ cho Pi extension gọi lại Elixir để tương tác Linear |
| **linear_graphql** | Pi extension tool — cho phép AI agent gọi Linear GraphQL API |
| **Auto Review** | Tính năng tùy chọn — AI review code trước khi gửi cho con người |
| **Agent Review** | Trạng thái Linear — AI đang review nội bộ |
| **Human Review** | Trạng thái Linear — chờ con người review PR |
| **Workpad** | Comment trên Linear issue — AI agent dùng để ghi tiến trình |
| **Continuation Turn** | Khi agent vẫn đang active, Pi nhận thêm prompt để tiếp tục |
| **Hot Reload** | Tự động tải lại `WORKFLOW.md` khi file thay đổi, không cần restart |
| **Stall Detection** | Phát hiện Pi bị treo (không phản hồi quá lâu) |
| **Exponential Backoff** | Chiến lược retry — đợi lâu dần sau mỗi lần thất bại |
| **Safety Policy** | Chính sách an toàn mặc định — chặn lệnh nguy hiểm, bảo vệ file nhạy cảm |
| **Front Matter** | Phần YAML cấu hình ở đầu file `WORKFLOW.md` (giữa hai `---`) |
| **Prompt Template** | Phần Markdown body của `WORKFLOW.md` — template gửi cho AI |
| **Elixir/OTP** | Ngôn ngữ lập trình và platform — mạnh cho hệ thống concurrent, chịu lỗi |
| **GenServer** | Elixir pattern cho process có trạng thái — dùng cho Orchestrator |
| **LiveView** | Phoenix framework — render dashboard web real-time |
| **Escript** | Elixir executable — đóng gói CLI thành file chạy được |
| **SSH Worker** | Chạy Pi agent trên máy từ xa qua SSH |
| **Blocker** | Issue ngăn issue khác bắt đầu — Symphony Pi kiểm tra trước khi dispatch |
| **Reconciliation** | Kiểm tra lại trạng thái — phát hiện issue đã chuyển state trong khi agent chạy |
| **Terminal State** | Trạng thái kết thúc — `Done`, `Closed`, `Cancelled`, `Duplicate` — khi đó agent dừng và workspace được cleanup |
| **Sidecar** | Thư mục lưu session data **bên ngoài** workspace clone — giúp repo không bị ô nhiễm file `.symphony-pi/` |
| **Preflight** | Kiểm tra trước khi chạy — validate Pi models, provider auth, workflow config |

---

## Giấy phép

Symphony Pi được phát hành dưới [Apache License 2.0](LICENSE).
