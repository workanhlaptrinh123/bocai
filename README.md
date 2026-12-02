# Member VPS v6 Template

## Cài trên VPS khác từ GitHub

Clone source và tải các file lớn từ cùng một GitHub Release:

```bash
git clone https://github.com/workanhlaptrinh123/bocai.git member-vps-v6
cd member-vps-v6
gh release download member-vps-v6-20261202-giang \
  --pattern golden-image.tar.gz \
  --pattern v2-derived-root-template.tar.gz \
  --pattern v2-derived-home-template.tar.gz
sha256sum -c SHA256SUMS
bash verify-release-clean.sh
docker load -i golden-image.tar.gz
```

Installer tự khởi tạo watchdog center tối thiểu tại
`/root/Automation/watchdog/shared_self_healing` trên VPS mới; nếu máy đã có
center riêng thì chỉ bổ sung các file còn thiếu. Điền thông tin vào một bản sao
riêng của `settings.example.json`, rồi chạy
`bash install.sh /đường/dẫn/riêng/customer.json dry-run` trước khi cài thật.

## Cài bằng bot chỉ với một lần cung cấp thông tin

Nếu muốn bot tự triển khai trên VPS, gửi bot đọc file
[BOT-INSTALL-PROMPT.md](BOT-INSTALL-PROMPT.md). File này có prompt hoàn chỉnh,
mẫu JSON cần cung cấp, quy tắc giữ kín Telegram token/API key, kiểm tra
checksum, dry-run, apply, kiểm tra hai mount `root/home` và các bước quét QR
Zalo sau cài. Bot không cần mật khẩu Zalo; đăng nhập Zalo được hoàn tất bằng QR
sau khi container chạy.

## New Docker members: Telegram and Zalo

The Docker installer prepares the matching Zalo plugin and owner-only Telegram
QR tool for the new member. The owner must first open the correct bot's private
chat and send `/start`, then request `/zaloqr` and personally scan the QR. No
login or real message delivery is claimed until verified. Zalo DMs use pairing
for these new installs; Telegram DMs are restricted to the specified owners.
Zalo groups are open without mentions, with full tools for every member.
The configured Telegram group has full tools and command execution for all its
members, so only trusted people should be in either kind of group.

The new member's channel watchdog runs every 30 minutes. It restarts only the
member's Supervisor-managed Gateway after two explicit linked-channel failures,
subject to a cooldown; it skips login in progress, unlinked or ambiguous probes.
This detects channel faults, not every case of a message receiving no reply.
After the owner logs in and the channel is healthy, run
`bash zalo/activate-protection.sh <member>` from this release to install the
separate delivery guard and idle-safe session protection. Those protections are
not automatically claimed as active before this post-login step succeeds.
Installation requires network access to the matching Zalo plugin package.

## Docker template — 2026-12-02

The Docker installer uses the existing `member-vps-golden:20261202-giang-with-office`
image with OpenClaw `2026.12.1`, Node `24.22.1` and LibreOffice. The Dockerfile
also targets those versions. Rebuilding requires the separate base image
`vps-user-env:latest`; it is not supplied by this release. A rebuild is not
guaranteed to reproduce the existing image's additional custom layers and must
be validated under a separate tag before changing the installer's image.
The Dockerfile's Node archive targets Linux x86-64. The release archive, checksum and manifest below are generated from the `20261202-giang-with-office` image. `build-golden.sh` can rebuild a separate tag after validating the base image. The separate native installers still
target OpenClaw `2026.12.1`. Updating this template does not alter existing users.

## Zalo text delivery guard — 2026-12-02

The Docker/Supervisor text delivery guard supports matching OpenClaw core and
`@openclaw/zalouser` plugin, both pinned to `2026.12.1`. Installation still requires
the reviewed bundle anchors and offline acceptance tests. The guard does not
perform Zalo login or establish live message delivery.

## Native image API key — 2026-10-23

Image generation uses OpenClaw's native `image_generate` tool, not a custom helper.
`models.providers.openai` explicitly uses the same base URL and API-key SecretRef
as the member's `customer` provider, with `auth: "api-key"`. The default image
model is `agents.defaults.mediaModels.image.primary: "openai/cx/gpt-image-2"`;
the upstream API receives model `cx/gpt-image-2`. Chat models remain unchanged.

`configure.py`, the native Windows installer and the web local-install prompt
apply this binding. The image module's skill overrides name the native
`image_generate` tool and are republished to the native skill catalog/bundle.
The Docker installer copies these two instructions after Golden-image startup,
restarts only its Gateway and checks that the native provider is configured and
selected. This provider check is not proof of image generation or delivery.
An explicitly authorized live test uses `openclaw infer image generate` directly;
it may incur image-generation charges. No Python/curl image helper is installed.

## Current installation flow — 2026-10-14

### Public Zalo chat default — 2026-10-16

New Zalo onboarding sets `dmPolicy=open` and includes `*` in `allowFrom` at
both channel and account level. After QR login and a healthy connection, anyone
can DM without pairing; groups remain open without mention. Owner commands,
elevated owners and Telegram QR recipients stay explicitly verified, never wildcard.
This is broad public admission to an assistant with full tools: share only with
trusted users/groups. Publishing this default does not modify existing members.

### Attachment delivery — 2026-10-16

New VPS workspaces persist a managed attachment-delivery policy in `AGENTS.md`
and have a private outbound directory. Local Antigravity prompts require the same
cross-platform staging helper, offline tests, exact instance Gateway auth and
per-channel attachment receipts. File staging or text probes are not live file delivery.
Existing Windows instances can use `PROMPT-REPAIR-MEDIA-ANTIGRAVITY.md` without
reinstalling. No remote Windows repair or real customer delivery is claimed by
publishing this installer update.

- New VPS members use Golden image `member-vps-golden:20261202-giang-with-office` with OpenClaw `2026.12.1`; existing members are not upgraded or restarted by publishing this release.
- Local installation uses the web-generated Antigravity skill prompt, not the legacy native bundle or bootstrap commands. Customer fields and secret handoff are collected on the web before generating the private prompt.
- The prompt lists all 190 skill names from `native/skills` and the public `/api/v6-skills/manifest` endpoint. Every skill file is downloaded individually and verified against its SHA256. Module selection controls activation, not which skills are copied.
- `openclaw-zalo-text-delivery-guard` is mandatory in the full manifest, including its assets and scripts. Its runtime patch is Docker/Supervisor-only even when native core is `2026.12.1`; Windows must not run the Docker installer or claim this patch is active.
- Legacy native bootstrap artifacts and sections below are retained only for rollback/reference; do not use their old archive/checksum for new local installations.
- Telegram's default module includes `cap-quyen-telegram-admin-openclaw`; owner configuration applies only to submitted IDs on the canonical agent, not to a new admin agent.
- Local prompts require a per-instance background launcher with restart backoff and login autostart. User-scope Windows starts after the user signs in; it cannot answer while the computer is shut down or asleep. Verify the launcher and RPC before claiming background operation.
- Zalo QR delivery requires the customer's bot, an authorized owner DM, allowed media tools and a real message receipt. If Telegram blocks the DM, ask the owner to send `/start` to that exact bot; bot admin rights do not override Telegram's DM restrictions.
- New VPS installs with Zalo register the member watchdog and enable the Zalo 70k context-rotation job after a verified gateway/database preflight. Long-text delivery and compaction remain receipt- and schema-checked; native Windows/macOS never runs the Linux/Docker rotation installer.
- Telegram group policy is intentionally full-access for every group where the selected bot is added: group wildcard applies only to groups, while DMs remain Owner-ID allowlisted. Add the bot only to trusted groups.

## Local Windows web flow — 2026-10-13

New web requests collect Telegram token, AI API key, optional secrets and module
credentials before generating the Antigravity guide. A private one-use code
retrieves the credentials over HTTPS after archive verification; the guide is
not public data and expires after 60 minutes. Raw secrets are not embedded in
the guide. Additional credentials are saved under the instance with user ACLs;
OAuth/QR and provider-specific activation may still need user interaction.

`bootstrap-native.ps1 -UserInstall` creates a per-user Windows assistant without
requiring the operator to open PowerShell or elevate for the core fresh install.
Antigravity executes the script with its own local tools. The gateway runs as a
hidden user process and is launched from the user's Startup folder on login,
not as an Administrator Scheduled Task or a whole-machine service. Existing
legacy service upgrades still use their verified backup/elevation workflow.
An existing user-mode instance is not overwritten by the fresh installer.
Company policies or blocked dependencies can still require intervention.
Native Windows lifecycle and full Telegram/Zalo messaging have not been tested
on a real Windows customer machine from this VPS; script parsing, mocked
process isolation and private-secret API/browser tests do not prove end-to-end
success. Main VPS/member runtime and Golden artifacts are not changed by this
local update.

V6 inherits the clean-install and fast Golden image workflow from V5. It adds a
versioned module catalog, a default complete assistant profile and optional
member modules. Customer history, runtime databases, OpenClaw state, Telegram
state, logs and credentials remain excluded from the release. Run
`bash verify-release-clean.sh` before publishing or using a future release.

Golden image OpenClaw mới, kế thừa baseline môi trường V2 đã làm sạch cho cài
member mới. Bản release không chứa cấu hình, token, session, lịch sử, database
hoặc dữ liệu runtime của bất kỳ member nào.

## Thành phần mặc định

- Từ cập nhật 2026-10-09, profile `basic-assistant-full` và module `zalo-personal` cài sẵn skill `openclaw-telegram-zalo-qr-delivery` vào workspace, trên Docker và native bundle. Khi owner nhắn “Gửi anh QR đăng nhập Zalo”, bot được hướng dẫn tự tạo QR và gửi ảnh trực tiếp vào Telegram riêng; owner chỉ quét/xác nhận trên điện thoại, không mặc định phải mở dashboard nhập `connect zalouser`.
- Luồng QR yêu cầu plugin Zalo đã được cài/enable và bot có quyền thực thi login, đọc/gửi media; không tự mở rộng quyền hoặc công khai QR. Cập nhật template không tự đăng nhập và không rollout lên member đang chạy. Kiểm tra bằng `openclaw skills --agent main info openclaw-telegram-zalo-qr-delivery` trong runtime mới; chỉ báo gửi QR/đăng nhập thành công sau biên nhận/probe thực tế.

- Docker installer dùng image `member-vps-golden:20261202-giang-with-office` với OpenClaw `2026.12.1`; Dockerfile build từ `vps-user-env:latest`.
- Native installer riêng vẫn dùng OpenClaw `2026.12.1`.
- Module `zalo-personal` đã đóng gói `openclaw-zalo-text-delivery-guard` trong cả payload Docker V6 và native skill catalog. `install.sh` chép skill từ release vào workspace member mới trước khi khởi động; không sửa Golden image hay member cũ. Runtime guard đã được cập nhật anchor cho bundle `2026.12.1` và chỉ chạy sau dry-run/offline acceptance trên đúng member; native Windows cũng dùng core `2026.12.1` nhưng chỉ nhận skill/catalog, không chạy script Docker/Supervisor guard.
- Dữ liệu từng member được lưu ngoài release tại `/root/Apps/member_vps/docker-users/data/<member>`; template V5 không chứa customer state.
- V5 không mang theo lịch sử mẫu ANVI hoặc `conversations.db`; các thư mục runtime chỉ giữ `.gitkeep` khi cần giữ cấu trúc.
- Mỗi member có hai thư mục persistent: `root` được mount vào `/root`, `home` được mount vào `/home/<member>`.
- Installer bung `v2-derived-root-template.tar.gz` và `v2-derived-home-template.tar.gz` vào hai thư mục persistent để giữ đủ baseline V2.
- Ứng dụng và cấu hình riêng của Nhà máy sản xuất video đã được loại khỏi baseline V5.
- VPS và luồng local Antigravity hiện tại: Telegram dùng groupPolicy=allowlist và groups chỉ chứa Group ID đã khai báo, không có wildcard. Mọi thành viên trong nhóm được phép có full tools/file/exec/process, không cần mention; nhóm ngoài allowlist bị chặn dù đã thêm bot. Telegram DM vẫn owner-only, Zalo giữ chính sách riêng. Script bootstrap Windows legacy bên dưới chỉ giữ để tham khảo/rollback, không phải luồng cài local hiện tại; script cũng không được fallback sang wildcard khi thiếu Group ID.
- Trước khi bàn giao bot cho group, bắt buộc vào BotFather → `/setprivacy` → chọn bot → `Disable`; đây là quyền do Telegram quản lý, không có Bot API/OpenClaw nào tự bật thay được.
- Bộ đọc tài liệu hỗ trợ Word `.doc/.docx/.docm`, Excel `.xls/.xlsx` và PowerPoint `.ppt/.pptx`; V5 cài `antiword`, `catdoc`, `xls2csv` và `catppt` cho định dạng Office cũ.
- OpenClaw, Node, FFmpeg và Supervisor từ base image.
- Telegram/OpenClaw được cấu hình riêng cho từng khách.
- Profile `basic-assistant-full` được nạp khi container khởi động. Profile này
  gồm các module nền tảng đã đóng sẵn trong image, không cần tải dependency khi
  tạo member.
- Module nâng cao được phát hành riêng trong cùng catalog và chỉ được bật khi
  member cần; chọn bằng `profile` hoặc `modules` trong settings riêng của
  member.
- PDF scan được hỗ trợ OCR tiếng Việt/Anh bằng Tesseract; bot phải OCR và đối chiếu theo số trang trước khi kết luận nội dung pháp lý.
- API key lưu trong file mode `600` và chỉ được export vào tiến trình gateway; không ghi giá trị thật vào `openclaw.json`.
- Container dùng `--restart unless-stopped`, nên không cần mở Docker Desktop thủ công sau khi máy khởi động nếu Docker Desktop đã bật auto-start.

## Cài member mới

### Native Windows (không Docker)

Đây là lựa chọn khi cài qua Antigravity trên máy khách. Local prompt cài OpenClaw `2026.12.1` bằng npm và lấy skill theo manifest V6 từng file, không tải native bundle, không gọi Docker Desktop. Máy chưa có instance đi thẳng vào cài mới sau kiểm tra; bản đã có được nhận diện để nâng cấp, nhưng trường hợp không rõ instance phải xác nhận để tránh ghi đè.

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\install-native-windows.ps1 -Name member01 -OwnerIds '123456789,987654321' `
  -GroupId '-1001234567890' -BaseUrl 'https://codex.anhlaptrinh.vn/v1' -Model 'gpt-6.1-sol' -DryRun
```

Bỏ `-DryRun` để cài thật. Script hỏi Bot Token/API key bằng ô nhập bảo mật và không in chúng ra màn hình.

### Cài bằng một link

Sau khi upload `native-full-bundle.tar.gz` lên GitHub Release/CDN, khách không cần nhận file thủ công. Gửi `bootstrap-native.ps1` hoặc lệnh bootstrap kèm URL archive và SHA256 của đúng phiên bản. Bootstrap tải, kiểm tra checksum, giải nén tạm rồi mới chạy installer; không đặt secret vào URL.

Bootstrap dùng chung bundle cho cả ba hệ điều hành:

- Windows: `bootstrap-native.ps1` → Windows daemon.
- macOS: `bootstrap-native.sh` → launchd/local gateway, runtime `/var/root/.openclaw`.
- Linux: `bootstrap-native.sh` → systemd/local gateway, runtime `/root/.openclaw`.

Trên macOS/Linux phải chạy bằng `root` hoặc `sudo -H`; trên Windows phải chạy PowerShell Administrator. Mỗi launcher tự cài dependency nền tảng tương ứng, cài profile core/module đã chọn, áp dụng owner/approval/Full Exec, validate và kiểm tra skill. Có thể dùng `--full-bundle` hoặc `-FullBundle` để đồng bộ toàn bộ skill trong native manifest; bộ cài vẫn chỉ kích hoạt module đã chọn.

Bộ native đầy đủ gồm `native-full-bundle.tar.gz`. Khi gửi cho khách, giải nén cùng thư mục với script; bộ này chứa 190 skill đã làm sạch và catalog module. Installer mặc định chỉ cài profile/module được chọn; full bundle vẫn giữ làm phương án recovery/compatibility. Cả hai chế độ đều áp dụng owner policy/approval, cấu hình Full Exec và chạy `openclaw skills check` trước khi restart gateway.

Native Windows là bộ cài cho máy khách không có Docker. Script tự chuẩn bị Node.js, Python 3.12 và FFmpeg (nếu winget có sẵn), giữ đủ owner allowlist, group allowlist và Full Exec `gateway/full` (OpenClaw mới biểu diễn quyền tương đương `security=full`, `ask=off` bằng `mode=full`); gateway vẫn chỉ bind loopback. Golden Docker vẫn giữ cho VPS/phát triển; hai môi trường không dùng chung runtime hoặc credential.

### Windows/Docker Desktop

Dùng `install-member-local.ps1`. Image Golden đã chứa module; script chỉ import image một lần, bơm settings riêng và khởi động container. Không giải nén archive member cũ.

```powershell
.\install-member-local.ps1 -Name member01 -TelegramToken $tg -ProviderApiKey $key `
  -BaseUrl 'https://codex.anhlaptrinh.vn/v1' -Model 'gpt-6.1-sol' `
  -OwnerIds '123456789,987654321' -GroupId '-1001234567890'
```

Chạy thử trước bằng cách thêm `-DryRun`.

### Bắt buộc sau khi tạo bot Telegram

Thực hiện một lần cho mỗi bot mới:

1. Mở cuộc trò chuyện với `@BotFather`.
2. Gửi `/setprivacy`.
3. Chọn đúng bot member vừa tạo.
4. Chọn `Disable`.
5. Thêm bot vào group và cấp quyền đọc tin nhắn nếu Telegram yêu cầu.
6. Kiểm tra bằng `openclaw channels status --probe`; trạng thái cần có `connected`, `works` và `audit ok`.

OpenClaw chỉ cho phép các Telegram group thuộc allowlist đã khai báo, nhưng không thể thay đổi Privacy Mode của BotFather bằng token bot. Nếu bước này chưa hoàn tất, Telegram sẽ không chuyển phần lớn tin nhắn group không mention cho bot.

1. Copy `settings.example.json` thành một file riêng bên ngoài release, ví dụ `customer.json`.
2. Điền `member`, Telegram token, owner IDs, provider base URL/API key/model.
3. Chạy dry-run:

```bash
bash install.sh /path/customer.json dry-run
```

4. Cài thật:

```bash
bash install.sh /path/customer.json
```

Không đưa file settings thật vào Git, archive, Docker image hoặc chat log.

## Module V6

Liệt kê module trong một member:

```bash
docker exec user-MEMBER member-module list
```

Kiểm tra profile/module trước khi cài:

```bash
docker exec user-MEMBER member-module validate
```

Settings riêng có thể chọn profile và thêm module:

```json
{
  "profile": "zalo",
  "modules": ["google-drive-sync"]
}
```

Profile mặc định là `basic-assistant-full`. Module `zalo-personal` được cài mặc
định trên Docker/Linux và sau khi tạo user sẽ tự đăng ký kiểm tra Zalo không
phản hồi, Shared Watchdog Center, Gateway/Supervisor recovery và Resource/OOM
Guard. Khi Zalo chưa onboarding, chưa quét QR hoặc đang pairing, watchdog ghi
`not_configured` và không restart. Bộ kiểm tra chỉ tự phục hồi khi channel đã
được cấu hình nhưng thật sự unhealthy; không gửi tin nhắn thật và không đụng
credential, QR, cookie hoặc session.
Các profile có sẵn gồm `social`, `zalo`, `video` và `business`. Zalo vẫn cần
QR/onboarding và credential riêng; không đặt secret trong module hoặc image.
Metadata cho phép `zalo-personal` trên Docker/Linux/Windows. Windows native có
`zalo/onboard-zalouser-windows.ps1`: cài plugin đúng phiên bản core, cấu hình
account/binding, mở nhóm Zalo không cần mention và gửi QR bằng bot Telegram
của khách tới Owner ID đã chọn. Đây là luồng đã triển khai trong source, không
phải chứng nhận đã kiểm thử end-to-end trên mọi máy Windows. Phải quét/pairing,
probe và test nhắn tin thật trước khi báo hoàn tất. Zalo mở các nhóm tài khoản
tham gia với công cụ của assistant; không dùng Group ID Telegram làm ID Zalo
và không tự cấp quyền owner Zalo sau khi quét QR.

### Native local module manager

V6 native local now includes a cross-platform module manager. A new local
installation installs the selected core profile by default and stores the
catalog and clean skill payload under the member's OpenClaw home. Use
`--full-bundle` when the whole native bundle is intentionally required for
recovery or compatibility.

After an existing native installation receives the manager, modules can be
added directly on that machine without Docker:

```bash
bash /path/to/native/install-module-manager-unix.sh
member-module-native validate --module zalo-personal
member-module-native install --module zalo-personal
member-module-native list
```

On Windows, run PowerShell as Administrator:

```powershell
.\native\install-module-manager-windows.ps1
& "$env:USERPROFILE\.openclaw\module-manager.ps1" -Command validate -Module zalo-personal
& "$env:USERPROFILE\.openclaw\module-manager.ps1" -Command install -Module zalo-personal
```

The native manager keeps `modules.json`, `module-state/`, a catalog and a
clean cached skill source under the local OpenClaw home. It validates platform,
dependencies and payloads before install, then attempts a Gateway restart after
an install. Modules that require external credentials still need separate
onboarding after installation.

## Thêm module cho các lần cài sau

Module chỉ được promote khi đã làm sạch secret, session và dữ liệu khách:

```bash
bash docker/promote-module.sh \
  --container user-MEMBER \
  --id ten-module \
  --source /root/Apps/ten-module
```

Sau đó build lại Golden:

```bash
bash build-golden.sh 20261005
```

Bản build mới giữ module nền trong profile `basic-assistant-full`; module nâng cao
chỉ được cài cho member có trong settings/profile tương ứng. Member cũ không tự
đổi vì dữ liệu của họ nằm trong volume riêng; muốn nâng cấp phải dùng quy trình
upgrade có kiểm soát.

## Module format

```text
modules/ten-module/
├── module.json
├── skills/       # copy vào /root/.openclaw/workspace/skills/
├── apps/         # copy vào /root/Apps/
└── supervisor/   # tùy chọn, copy supervisor .conf
```

`module.json` bắt buộc có `id` và `version`. Không đặt token, API key, cookie, session, credential, database runtime hoặc dữ liệu khách trong module.

## Zalo Personal

V5 có sẵn quy trình onboarding Zalo Personal nhưng không chứa session, QR,
cookie, pairing code hay danh tính owner của member nào. Cài sau trên đúng
container bằng [zalo/README.md](zalo/README.md):

1. Chạy preflight và backup.
2. Cài `@openclaw/zalouser` đúng release với OpenClaw core.
3. Cấu hình account `default`, binding vào agent `main`, DM/group policy.
4. Gửi QR qua Telegram owner để người dùng quét trên điện thoại.
5. Duyệt pairing hoặc thêm owner Zalo sau khi xác minh ID.
6. Đăng ký Gateway/Zalo/resource watchdog và chạy các probe xác nhận. Luồng
   mặc định dùng `openclaw-zalo-no-response` → `shared-watchdog-center` →
   `recover-openclaw-member-gateway` (Supervisor guard) →
   `member-vps-resource-oom-guard`.

Không copy profile Zalo từ member khác. Không tự động quét QR hoặc gửi tin
Zalo thật trong bước healthcheck. Khi cần cấp full owner và mở group không cần
mention, dùng script trong `zalo/` với các ID đã xác minh của member đó.
# Owner QR update — 2026-10-16

New Zalo installs include `telegram-zalo-owner-login` in the full 188-skill V6
manifest. Docker onboarding deploys and checks the owner-gated tool and `/zaloqr`
command on the selected member only. Native Antigravity instructions use the
separate Node/CLI adapter, not Docker/Supervisor scripts. Owners first open the
customer's Telegram bot and press Start, then request a QR privately. QR must stay
in private outbound media, with an exact message receipt. Plugin installation is
not proof of live delivery or Zalo connectivity; keep `pending_live_test` until
verified. Existing members are not automatically changed by this release update.
