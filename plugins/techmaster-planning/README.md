# techmaster-planning

Plugin Claude Code cho TechMaster-Deploy. Chứa skill `planning-with-files`: ghi kế hoạch ra file Markdown trước khi sửa code, đánh dấu tiến độ từng bước và chạy đúng cổng kiểm chứng của dự án trước khi kết thúc.

## Thành phần

| Loại | Tên | Mô tả |
|---|---|---|
| Skill | `planning-with-files` | Gọi đầy đủ là `techmaster-planning:planning-with-files`. |

## Cài đặt

Từ marketplace của repo này:

```text
/plugin marketplace add dangvien-dev/TechMaster-Deploy
/plugin install techmaster-planning@techmaster-deploy-tools
```

Thử cục bộ, không cần cài:

```bash
claude --plugin-dir ./plugins/techmaster-planning
```

## Lưu ý

- Số phiên bản plugin (`plugin.json`) độc lập với `version.txt` của ứng dụng.
- Thư mục `plugins/` và `.claude-plugin/` nằm ngoài allowlist của `Assert-DeployPath`, nên `App/Build-UpdateIndex.ps1` bỏ qua chúng và `update-source.json` không đổi.
- Skill này bổ trợ cho `.claude/skills/release-index-sync` và `.claude/skills/wpf-powershell-runner`; không thay thế `CLAUDE.md` hay `DESIGN.md`.
