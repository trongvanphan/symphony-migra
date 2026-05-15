# Superpowers - Hướng Dẫn Sử Dụng (Tiếng Việt)

> **Framework kỹ năng cho AI coding agent** — Bộ phương pháp luận phát triển phần mềm hoàn chỉnh, giúp AI agent của bạn làm việc có kỷ luật, có quy trình, thay vì viết code bừa bãi.

---

## Mục lục

1. [Superpowers là gì?](#superpowers-là-gì)
2. [Triết lý cốt lõi](#triết-lý-cốt-lõi)
3. [Cài đặt](#cài-đặt)
4. [Cách hoạt động](#cách-hoạt-động)
5. [Workflow cơ bản](#workflow-cơ-bản)
6. [Danh sách Skills đầy đủ](#danh-sách-skills-đầy-đủ)
7. [Cách dùng Skills](#cách-dùng-skills)
8. [Tạo Skill riêng](#tạo-skill-riêng)
9. [Câu hỏi thường gặp](#câu-hỏi-thường-gặp)
10. [Thuật ngữ](#thuật-ngữ)

---

## Superpowers là gì?

**Superpowers** là bộ framework kỹ năng (skills framework) và phương pháp luận phát triển phần mềm dành cho AI coding agents. Thay vì để AI tự do viết code theo hướng đầu tiên nghĩ ra, Superpowers buộc AI tuân theo một quy trình kỷ luật:

1. **Hỏi trước, code sau** — AI phải hiểu bạn muốn gì trước khi viết bất kỳ dòng code nào
2. **Lên kế hoạch chi tiết** — Mỗi task nhỏ gọn 2-5 phút, có đường dẫn file, code mẫu, bước verify
3. **TDD bắt buộc** — Viết test trước, xem test fail, rồi mới viết code
4. **Review tự động** — Sau mỗi task, AI tự review hoặc nhờ AI khác review
5. **Chạy song song** — Nhiều task độc lập được giao cho nhiều subagent chạy cùng lúc

### Vấn đề mà Superpowers giải quyết

Khi bạn yêu cầu AI viết code, nó thường:
- Nhảy thẳng vào code mà không hỏi rõ yêu cầu
- Không viết test
- Không review lại code của chính mình
- Lạc đề khi task phức tạp

Superpowers ép AI tuân thủ quy trình kỷ luật, giống như có một senior engineer giám sát.

### Ai nên dùng?

- Developer dùng AI coding agent (Claude Code, OpenCode, Cursor, Codex...)
- Team muốn AI viết code có chất lượng ổn định, có thể review được
- Người muốn tự động hóa quy trình phát triển phần mềm với AI

---

## Triết lý cốt lõi

| Nguyên tắc | Giải thích |
|-----------|------------|
| **Test-Driven Development** | Luôn viết test trước, code sau |
| **Systematic over ad-hoc** | Quy trình có hệ thống, không đoán mò |
| **Complexity reduction** | Đơn giản là mục tiêu số 1 |
| **Evidence over claims** | Phải verify trước khi khai báo hoàn thành |
| **YAGNI** | You Aren't Gonna Need It — không viết code không cần |
| **DRY** | Don't Repeat Yourself — không lặp code |

---

## Cài đặt

### OpenCode

Thêm vào file `opencode.json` (toàn cục hoặc theo project):

```json
{
  "plugin": ["superpowers@git+https://github.com/obra/superpowers.git"]
}
```

Restart OpenCode. Plugin tự cài và register tất cả skills.

**Verify:** Hỏi AI: *"Tell me about your superpowers"*

### Claude Code

**Cách 1 — Official Marketplace:**
```bash
/plugin install superpowers@claude-plugins-official
```

**Cách 2 — Superpowers Marketplace:**
```bash
/plugin marketplace add obra/superpowers-marketplace
/plugin install superpowers@superpowers-marketplace
```

### Codex CLI

```bash
/plugins
# Tìm "superpowers" → Install Plugin
```

### Gemini CLI

```bash
gemini extensions install https://github.com/obra/superpowers
```

### Cursor

Trong Cursor Agent chat:
```
/add-plugin superpowers
```

### Factory Droid

```bash
droid plugin marketplace add https://github.com/obra/superpowers
droid plugin install superpowers@superpowers
```

### GitHub Copilot CLI

```bash
copilot plugin marketplace add obra/superpowers-marketplace
copilot plugin install superpowers@superpowers-marketplace
```

> **Lưu ý:** Nếu bạn dùng nhiều agent khác nhau, cần cài Superpowers riêng cho từng cái.

---

## Cách hoạt động

### Architecture

```
Bạn gửi yêu cầu
       │
       ▼
┌─────────────────────────────────┐
│  Superpowers Bootstrap           │
│  (tự động inject vào mỗi chat)   │
└──────────────┬──────────────────┘
               │
               ▼
    Skill nào phù hợp?
               │
    ┌──────────┼──────────┐
    ▼          ▼          ▼
 brainstorming  debugging  TDD
    │          │          │
    ▼          ▼          ▼
 Viết kế hoạch  Sửa bug   Viết test
    │                    trước
    ▼
 subagent-driven-dev
 (giao task cho AI con)
    │
    ▼
  Kết quả cuối cùng
```

### Hai việc Superpowers làm

1. **Inject bootstrap context** — Thêm nhận thức superpowers vào mọi cuộc hội thoại, ép AI kiểm tra skill phù hợp trước khi hành động
2. **Register skills** — Đăng ký thư mục skills để agent tự động phát hiện

### Nguyên tắc kích hoạt

- AI **bắt buộc** kiểm tra skill trước MỌI hành động
- Chỉ cần 1% khả năng skill phù hợp → phải invoke
- Skill là **quy trình bắt buộc**, không phải gợi ý

---

## Workflow cơ bản

### Workflow 1: Xây tính năng mới

```
Bạn: "Thêm dark mode cho app"
         │
         ▼
    ┌─────────────┐
    │ brainstorming│ ← AI hỏi bạn muốn gì, đề xuất thiết kế
    └──────┬──────┘
           │ Bạn duyệt thiết kế
           ▼
    ┌──────────────────┐
    │ using-git-worktree│ ← Tạo branch riêng, workspace cách ly
    └──────┬───────────┘
           │
           ▼
    ┌──────────────┐
    │ writing-plans│ ← Chia nhỏ thành task 2-5 phút
    └──────┬───────┘
           │ Bạn duyệt kế hoạch
           ▼
    ┌──────────────────────────┐
    │ subagent-driven-development│ ← Giao mỗi task cho 1 AI con
    └──────┬───────────────────┘
           │   Mỗi task:
           │   ├── test-driven-development (viết test trước)
           │   └── requesting-code-review (review sau)
           ▼
    ┌─────────────────────────┐
    │ finishing-a-dev-branch  │ ← Verify, merge/PR/cleanup
    └─────────────────────────┘
```

### Workflow 2: Sửa bug

```
Bạn: "Fix lỗi login không hoạt động"
         │
         ▼
    ┌──────────────────┐
    │ systematic-debug  │ ← 4-phase root cause analysis
    │                  │   1. Quan sát hiện tượng
    │                  │   2. Thu hẹp phạm vi
    │                  │   3. Xác định nguyên nhân gốc
    │                  │   4. Đề xuất fix
    └──────┬───────────┘
           │
           ▼
    ┌───────────────────┐
    │ verification-before│ ← Chạy test, confirm fix
    │ -completion       │
    └───────────────────┘
```

### Workflow 3: Nhận code review feedback

```
Reviewer gửi feedback
         │
         ▼
    ┌────────────────────┐
    │ receiving-code-review│ ← Phân tích feedback kỹ thuật
    │                    │   Không đồng ý mù quáng
    └──────┬─────────────┘
           │
           ▼
    Fix theo feedback (nếu hợp lý)
```

---

## Danh sách Skills đầy đủ

### Skills Quy trình (Process Skills)

Được kích hoạt **đầu tiên**, quyết định CÁCH tiếp cận task.

| Skill | Khi nào dùng | Mô tả |
|-------|-------------|--------|
| **brainstorming** | Trước khi tạo tính năng, component, sửa behavior | AI hỏi bạn ý muốn, khám phá yêu cầu, đề xuất thiết kế |
| **systematic-debugging** | Khi gặp bug, test fail, behavior bất thường | 4-phase root cause: quan sát → thu hẹp → nguyên nhân → fix |
| **test-driven-development** | Khi implement bất kỳ feature/bugfix nào | RED-GREEN-REFACTOR: test fail → viết code → test pass |
| **writing-plans** | Khi có spec, cần chia nhỏ thành tasks | Kế hoạch chi tiết, mỗi task 2-5 phút |
| **executing-plans** | Khi có plan, cần thực thi có checkpoint | Chạy theo batch, review giữa chừng |
| **verification-before-completion** | Trước khi khai báo xong, fix xong | Chạy verify commands, có bằng chứng mới kết luận |

### Skills Thực thi (Implementation Skills)

| Skill | Khi nào dùng | Mô tả |
|-------|-------------|--------|
| **dispatching-parallel-agents** | 2+ task độc lập, không phụ thuộc nhau | Giao nhiều task chạy song song |
| **subagent-driven-development** | Thực thi plan trong session hiện tại | Mỗi task = 1 subagent mới, review 2 tầng |
| **using-git-worktrees** | Cần workspace cách ly cho feature mới | Tạo git worktree trên branch riêng |
| **finishing-a-development-branch** | Hoàn thành, test pass, cần tích hợp | Verify → chọn merge/PR/keep/discard |

### Skills Hợp tác (Collaboration Skills)

| Skill | Khi nào dùng | Mô tả |
|-------|-------------|--------|
| **requesting-code-review** | Hoàn thành task, trước khi merge | Review theo plan, báo cáo theo severity |
| **receiving-code-review** | Nhận feedback từ reviewer | Phân tích kỹ, không đồng ý mù quáng |

### Skills Meta

| Skill | Mô tả |
|-------|--------|
| **using-superpowers** | Giới thiệu hệ thống skills — cách tìm và dùng |
| **writing-skills** | Tạo skill mới theo best practices |
| **skill-creator** | Tạo, sửa, tối ưu skills |

### Skills Chuyên biệt (Domain Skills)

| Skill | Mô tả |
|-------|--------|
| **deploy-to-vercel** | Deploy app lên Vercel |
| **vercel-react-best-practices** | Tối ưu React/Next.js theo chuẩn Vercel |
| **vercel-composition-patterns** | React composition patterns (compound components, render props...) |
| **vercel-react-native-skills** | React Native/Expo best practices |
| **web-design-guidelines** | Review UI theo Web Interface Guidelines |
| **html-slides** | Tạo presentation HTML (không cần PowerPoint) |
| **pptx** | Tạo/sửa file .pptx |
| **graphify** | Chuyển bất kỳ input nào thành knowledge graph |
| **my-drawio** | Tạo/sửa diagram Draw.io |
| **codebase-to-course** | Biến codebase thành khóa học tương tác HTML |
| **write-hdsd-vn** | Viết HDSD tiếng Việt cho codebase |

---

## Cách dùng Skills

### Tự động (khuyến dùng)

Skills tự động kích hoạt khi AI nhận diện task phù hợp. Bạn không cần làm gì cả.

Ví dụ: Bạn nói *"Thêm tính năng export PDF"* → AI tự gọi `brainstorming` → hỏi bạn yêu cầu → lên kế hoạch → implement.

### Thủ công

Bạn có thể yêu cầu AI gọi skill cụ thể:

```
Dùng brainstorming để thiết kế tính năng thanh toán
```

```
Chạy systematic-debugging cho lỗi crash khi scroll
```

### Thứ tự ưu tiên

Khi nhiều skill cùng phù hợp:

1. **Process skills trước** (brainstorming, debugging) — quyết định CÁCH tiếp cận
2. **Implementation skills sau** (TDD, subagent) — hướng dẫn thực thi

### Trong OpenCode

Dùng `skill` tool:

```
skill list              # Xem tất cả skills
skill load brainstorming # Load skill cụ thể
```

---

## Tạo Skill riêng

### Personal Skills (cho riêng bạn)

Tạo tại `~/.config/opencode/skills/my-skill/SKILL.md`:

```markdown
---
name: my-skill
description: Use when [điều kiện] - [nó làm gì]
---

# My Skill

[Nội dung skill của bạn]
```

### Project Skills (cho project cụ thể)

Tạo tại `.opencode/skills/my-skill/SKILL.md` trong thư mục project.

### Thứ tự ưu tiên

**Project skills** > Personal skills > Superpowers skills

### Cấu trúc file SKILL.md

```markdown
---
name: skill-name
description: Use when [trigger condition] - [what it does]
---

# Skill Name

## Nội dung hướng dẫn
...
```

Phần YAML frontmatter (`---`) chứa metadata. Phần body chứa hướng dẫn chi tiết mà AI sẽ tuân theo.

---

## Câu hỏi thường gặp

### Q: Superpowers có tốn phí thêm không?

**A:** Không. Superpowers là open source (MIT license). Nó chạy trên AI agent bạn đã có, không gọi API riêng.

### Q: Có cần cấu hình gì sau khi cài không?

**A:** Không. Sau khi cài plugin và restart agent, Superpowers tự kích hoạt. AI tự động nhận diện skill phù hợp.

### Q: Superpowers có làm chậm AI không?

**A:** Có thêm bước hỏi ý kiến và lên kế hoạch, nhưng đổi lại code chất lượng cao hơn nhiều. Tổng thể nhanh hơn vì sửa ít bug hơn.

### Q: Có thể tắt một skill cụ thể không?

**A:** Hiện tại chưa có cơ chế tắt skill riêng lẻ. Bạn có thể override bằng cách tạo project skill cùng tên.

### Q: Superpowers hỗ trợ agent nào?

**A:** Claude Code, OpenCode, Codex CLI, Codex App, Gemini CLI, Cursor, GitHub Copilot CLI, Factory Droid.

### Q: Làm sao cập nhật Superpowers?

**A:** Tùy agent. Với OpenCode, restart agent sẽ tự cập nhật. Nếu không, xóa cache package và restart lại.

### Q: Superpowers khác gì với system prompt thông thường?

**A:** System prompt tĩnh — viết sẵn, không thay đổi. Superpowers là **skills động** — mỗi skill chỉ load khi cần, có quy trình rõ ràng, và tự động kích hoạt theo context.

---

## Thuật ngữ

| Thuật ngữ | Giải thích |
|-----------|------------|
| **Skill** | Một đơn vị hướng dẫn mà AI tuân theo khi task phù hợp |
| **Bootstrap** | Context tự động inject vào mỗi chat, giúp AI nhận diện skills |
| **Invoke** | Kích hoạt/load một skill |
| **Subagent** | Một phiên AI con được tạo để xử lý một task cụ thể |
| **Worktree** | Git worktree — workspace cách ly trên branch riêng |
| **TDD** | Test-Driven Development — viết test trước, code sau |
| **RED-GREEN-REFACTOR** | Chu trình TDD: test fail (red) → code pass (green) → tối ưu (refactor) |
| **YAGNI** | You Aren't Gonna Need It — không viết code cho tính năng chưa cần |
| **DRY** | Don't Repeat Yourself — không lặp lại logic |
| **Quorum** | Số lượng cần thiết để đồng thuận (dùng trong review) |
| **Checkpoint** | Điểm dừng giữa các batch để review tiến độ |
| **Severity** | Mức độ nghiêm trọng của issue: critical, major, minor |
| **Spec compliance** | Review code có đúng specification không |
| **Code quality review** | Review chất lượng code (style, pattern, readability) |
| **Plugin** | Gói mở rộng cài vào AI agent |
| **YAML frontmatter** | Phần metadata trong file SKILL.md, nằm giữa `---` |
| **Trigger** | Điều kiện để skill tự động kích hoạt |
| **Root cause** | Nguyên nhân gốc của bug (không phải triệu chứng) |
