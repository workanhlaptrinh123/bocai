# Prompt cài Member VPS v6 bằng bot

File này dành cho bot/agent có quyền shell trên VPS đích. Bot phải đọc toàn bộ
file này trước khi bắt đầu. Người dùng chỉ cần cung cấp thông tin ở mục 1; bot
tự tải template, kiểm tra checksum, cài đặt, kiểm tra và báo kết quả.

## Prompt copy cho bot

Dán nguyên khối dưới đây vào bot triển khai:

```text
Bạn là bot triển khai Member VPS v6. Hãy đọc file BOT-INSTALL-PROMPT.md trong
repo https://github.com/workanhlaptrinh123/bocai trước khi thao tác.

Mục tiêu là tạo một member Docker mới, độc lập dữ liệu, dùng OpenClaw
2026.12.1 và @openclaw/zalouser 2026.12.1. Chỉ thao tác trên VPS hiện tại.
Không sửa, restart, xoá hoặc ghi đè member/container đã tồn tại.

Hãy hỏi người dùng một lần duy nhất để lấy các trường bắt buộc trong mục
"Thông tin cần cung cấp". Không hỏi lại trường đã hợp lệ. Token và API key là
secret: không in ra màn hình, không ghi vào log/chat, không commit vào Git và
không gửi lại trong báo cáo.

Sau khi đủ thông tin:
1. Kiểm tra root/sudo, Docker đang chạy, còn ít nhất 20 GB trống, và các lệnh
   git, curl, sha256sum, tar, python3 có sẵn.
2. Clone hoặc cập nhật repo vào một thư mục mới. Không xoá thư mục cũ:
   https://github.com/workanhlaptrinh123/bocai
3. Tải release member-vps-v6-20261202-giang gồm golden-image.tar.gz,
   v2-derived-root-template.tar.gz, v2-derived-home-template.tar.gz và
   SHA256SUMS. Nếu có gh thì dùng gh release download; nếu không có gh thì
   tải từ GitHub Release URL bằng curl.
4. Chạy sha256sum -c SHA256SUMS. Nếu sai checksum thì dừng ngay.
5. Chạy docker load -i golden-image.tar.gz rồi kiểm tra image có OpenClaw
   2026.12.1, Node 24.22.1 và LibreOffice.
6. Tạo customer.json mode 600 từ thông tin người dùng. Không hiển thị nội dung
   file sau khi tạo. Không đặt file này vào Git.
7. Chạy bash install.sh customer.json dry-run. Nếu dry-run lỗi, báo lỗi đã
   khử secret và dừng; không chạy apply.
8. Chỉ sau khi dry-run đạt, chạy bash install.sh customer.json.
9. Kiểm tra container user-<member>, hai mount root/home, config validate,
   health, OpenClaw version và Zalo plugin version. Chạy openclaw channels
   status --probe nhưng không gọi đó là Zalo connected nếu chưa quét QR.
10. Báo đường dẫn member, tên container, version, mount, kết quả checksum và
    các bước QR còn phải làm. Không in token, API key, gateway token hoặc
    toàn bộ openclaw.json.

Nếu member hoặc container đã tồn tại, dừng và hỏi người dùng chọn tên khác.
Không dùng rm -rf, docker volume prune, docker system prune, git clean -fdx
hoặc lệnh xoá dữ liệu để chữa lỗi. Không tự đăng nhập Zalo/Telegram bằng cách
đoán credential. Sau khi người dùng quét QR và yêu cầu bật bảo vệ, chạy:
bash <release-dir>/zalo/activate-protection.sh <member>
rồi kiểm tra lại config validate, health và channels status --probe.
```

## 1. Thông tin cần cung cấp

Bot phải thu thập đủ các trường sau. Có thể gửi một JSON tương tự mẫu này
trong chat riêng với bot; thay toàn bộ giá trị mẫu:

```json
{
  "member": "member01",
  "assistant_name": "Trợ lý của bạn",
  "owner_ids": ["123456789"],
  "group_id": "-1001234567890",
  "telegram_token": "TELEGRAM_BOT_TOKEN",
  "base_url": "https://codex.anhlaptrinh.vn/v1",
  "api_key": "PROVIDER_API_KEY",
  "model": "gpt-6.1-sol",
  "profile": "basic-assistant-full",
  "modules": []
}
```

Quy tắc xác thực:

- `member`: bắt đầu bằng chữ thường, chỉ gồm chữ thường, số, `_`, `-`,
  dài tối đa 64 ký tự. Đây là tên member và hậu tố container.
- `assistant_name`: tuỳ chọn; mặc định là tên member.
- `owner_ids`: một hoặc nhiều Telegram user ID dạng số dương. Không dùng
  username, tên hiển thị hoặc wildcard.
- `group_id`: bắt buộc là Telegram group ID âm dạng `-100...`. Không dùng
  `*`, để trống hoặc ID dương. Nếu chưa có group, người dùng phải tạo group
  và lấy ID trước khi cài.
- `telegram_token`: token bot lấy từ BotFather. Đây là secret.
- `base_url`: URL API đầy đủ, dùng HTTPS khi có thể.
- `api_key`: API key tương ứng với `base_url`. Đây là secret.
- `model`: mặc định `gpt-6.1-sol`; bot không tự đổi model nếu người dùng
  đã chọn model hợp lệ.
- `profile`: mặc định `basic-assistant-full`.
- `modules`: danh sách module bổ sung, mặc định `[]`.

Không cần cung cấp mật khẩu Zalo. Zalo Personal sẽ được cài cùng core; đăng
nhập cần quét QR sau khi container chạy.

## 2. Quy trình lệnh chuẩn trên VPS Linux

Bot thay `<member>` và các trường settings bằng giá trị đã xác thực. Không
đưa secret vào tham số dòng lệnh hoặc URL.

```bash
set -Eeuo pipefail
REPO_URL='https://github.com/workanhlaptrinh123/bocai.git'
RELEASE='member-vps-v6-20261202-giang'
RELEASE_DIR='/root/Apps/member_vps/template-releases/member-vps-v6-20261202-giang'
mkdir -p /root/Apps/member_vps/template-releases
if [[ -d "$RELEASE_DIR/.git" ]]; then
  git -C "$RELEASE_DIR" pull --ff-only
else
  git clone "$REPO_URL" "$RELEASE_DIR"
fi
cd "$RELEASE_DIR"

if command -v gh >/dev/null 2>&1 && gh release download "$RELEASE" \
    --repo workanhlaptrinh123/bocai \
    --pattern 'golden-image.tar.gz' \
    --pattern 'v2-derived-*.tar.gz' \
    --pattern 'SHA256SUMS'; then
  :
else
  for file in golden-image.tar.gz v2-derived-root-template.tar.gz \
              v2-derived-home-template.tar.gz SHA256SUMS; do
    curl --fail --location --retry 3 \
      -o "$file" \
      "https://github.com/workanhlaptrinh123/bocai/releases/download/$RELEASE/$file"
  done
fi

sha256sum -c SHA256SUMS
docker load --input golden-image.tar.gz
```

Nếu thư mục release đã tồn tại, bot phải kiểm tra đó là repo đúng và dùng
`git pull --ff-only`; không xoá thư mục để clone lại.

## 3. Tạo settings an toàn

Bot phải tạo file riêng ngoài Git:

```bash
umask 077
SETTINGS="$RELEASE_DIR/customer.json"
# Dùng cơ chế secret input của bot để ghi JSON; không echo secret và không
# truyền token/API key trong argv. Sau khi ghi:
chmod 600 "$SETTINGS"
```

Nội dung phải có đúng các trường mà `configure.py` yêu cầu. Không chạy
`git add`, `git commit`, `git push` với file settings. Sau khi cài xong,
bot có thể xoá file settings nếu người dùng không cần giữ lại; phải hỏi trước
khi xoá.

## 4. Dry-run, apply và kiểm tra

```bash
cd "$RELEASE_DIR"
bash install.sh "$SETTINGS" dry-run
bash install.sh "$SETTINGS"

docker inspect "user-<member>" \
  --format '{{range .Mounts}}{{println .Source "->" .Destination}}{{end}}'

docker exec "user-<member>" openclaw --version
docker exec "user-<member>" openclaw config validate
docker exec "user-<member>" openclaw health
docker exec "user-<member>" openclaw channels status --probe
```

Kết quả hợp lệ phải có các mount:

```text
/root/Apps/member_vps/docker-users/data/<member>/root -> /root
/root/Apps/member_vps/docker-users/data/<member>/home -> /home/<member>
```

Installer giữ cấu trúc này:

```text
/root/Apps/member_vps/docker-users/data/<member>/
├── root/
└── home/
```

Installer tự tạo watchdog center tối thiểu tại
`/root/Automation/watchdog/shared_self_healing` nếu VPS mới chưa có. Nó không
ghi đè các file center đã tồn tại.

## 5. Hoàn tất Zalo/Telegram

Sau khi apply:

1. Owner mở private chat với đúng Telegram bot và gửi `/start`.
2. Owner yêu cầu bot gửi `/zaloqr`.
3. Owner quét QR Zalo trên điện thoại.
4. Bot chạy lại:
   ```bash
   docker exec "user-<member>" openclaw channels status --probe
   docker exec "user-<member>" openclaw health
   ```
5. Chỉ khi probe báo linked/running/connected mới báo Zalo đã kết nối.
6. Khi người dùng yêu cầu bật bảo vệ:
   ```bash
   bash "$RELEASE_DIR/zalo/activate-protection.sh" "<member>"
   ```

Không tự động gửi tin nhắn thật để thử nếu chưa được người dùng yêu cầu.
Không báo “đã gửi thành công” chỉ dựa trên việc file cấu hình hoặc QR đã tạo.

