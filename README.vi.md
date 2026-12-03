# Optimize Cardputer Zero

Bộ công cụ dạng menu giúp giải phóng RAM và CPU chạy nền trên **M5 CardputerZero** (Raspberry Pi Compute Module 0, RAM 512 MB), và cài bản **Claude Code** tiết kiệm bộ nhớ cùng terminal **ZeroTerm**, trình duyệt **ZeroBrowser** và **vnimed**, bộ gõ tiếng Việt cho cả máy.

English: [README.md](README.md)

```
┌──────────────────── Cardputer Optimize ────────────────────┐
│ Bộ nhớ: 282 / 446 MB trống                                 │
│                                                            │
│   1  Xem tình trạng máy                                    │
│   2  Tối ưu nhanh (khuyên dùng)                            │
│   3  Chọn từng tối ưu                                      │
│   4  Mỗi tối ưu làm gì?                                    │
│   5  Claude Code                                           │
│   6  Terminal ZeroTerm                                     │
│   7  Trình duyệt ZeroBrowser                               │
│   8  Launcher có Alt+Tab chuyển app                        │
│   9  Gõ tiếng Việt (vnimed)                                │
│  10  Hoàn tác mọi tối ưu                                   │
│  11  Sao lưu thiết lập hiện tại                            │
│  12  Khởi động lại máy                                     │
│  13  Ngôn ngữ (Language)                                   │
└────────────────────────────────────────────────────────────┘
```

## Bắt đầu nhanh

Kết nối vào máy qua SSH (hoặc mở terminal trên máy) rồi chạy:

```bash
git clone https://github.com/xnohat/optimize-cardputer-zero
cd optimize-cardputer-zero
sudo ./cardputer-optimize.sh
```

Sau đó:

1. Chọn **Tối ưu nhanh (khuyên dùng)** và trả lời các câu hỏi.
2. Chọn **Claude Code** rồi **Cài hoặc cập nhật Claude Code** nếu bạn muốn dùng.
3. Chọn **Terminal ZeroTerm** rồi **Cài hoặc cập nhật ZeroTerm** nếu bạn muốn dùng.
4. Chọn **Trình duyệt ZeroBrowser** rồi **Cài hoặc cập nhật ZeroBrowser** nếu bạn muốn dùng.
5. Chọn **Khởi động lại máy**.

Dùng phím mũi tên để di chuyển, Enter để chọn, phím cách để đánh dấu, Esc để quay lại.

Menu mặc định là tiếng Anh. Chọn mục **11 Language** để chuyển sang Tiếng Việt (hoặc 简体中文, 한국어, 日本語); lựa chọn được ghi nhớ cho các lần sau.

Mọi thay đổi đều hoàn tác được ngay trong menu bằng **Hoàn tác mọi tối ưu**.

## Vì sao máy 512 MB chỉ hiện khoảng 350 MB?

RAM vẫn đủ, nhưng bị chia trước khi Linux khởi động:

| Phần | Dung lượng |
|---|---|
| RAM vật lý | 512 MB |
| Giữ riêng cho chip đồ hoạ (`gpu_mem=128`) | −128 MB |
| Kernel giữ | khoảng −32 MB |
| `free -m` hiển thị | 352 MB |

Driver màn hình của máy gần như không dùng phần giữ cho đồ hoạ, nên lấy lại được gần hết.

## Các tối ưu làm gì

| Id | Làm gì | Được gì | Đánh đổi | Cần khởi động lại |
|---|---|---|---|---|
| `gpu` | Hạ phần giữ cho đồ hoạ từ 128 MB xuống 32 MB | +94 MB RAM | Chưa thấy; màn hình, launcher, camera vẫn chạy | có |
| `swap` | Thay swap zram mặc định bằng zswap: bộ nhớ nén tự chuyển dữ liệu lâu không dùng nhất ra file swap 1 GB trên thẻ SD | Chương trình lớn chạy chậm đi chứ không bị tắt; dữ liệu đang dùng vẫn nằm trong bộ nhớ nén nhanh | Ghi thẻ SD nhiều hơn khi RAM căng; cần trống 3 GB | có |
| `wifi` (tuỳ chọn) | Tắt tiết kiệm điện Wi-Fi | Không tiết kiệm RAM hay CPU. Khi dùng SSH, bỏ được những lần phím bấm thỉnh thoảng trễ khoảng 100 ms | Tốn pin hơn | không |
| `services` | Tắt `rpcbind`, `nfs-blkmap`, `packagekit` | Khoảng 40 MB lúc khởi động | Không dùng được NFS và cửa hàng phần mềm trên desktop (`apt` vẫn dùng được) | không |
| `usb` | Cho card mạng USB ngủ khi rảnh | Ngắt USB từ khoảng 8000 lần/giây về 0 | Nếu cắm dây mạng mà không nhận thì hoàn tác mục này | không |
| `audio` | Buffer âm thanh lớn hơn (5 ms → 43 ms) | CPU của launcher + âm thanh từ khoảng 14% xuống 4% một nhân | Âm thanh phát trễ thêm khoảng 40 ms | có |
| `desktop` | Tắt desktop Raspberry Pi | +150 MB RAM | Không còn desktop trên HDMI; launcher, SSH, terminal vẫn chạy | không |

**Tối ưu nhanh** bật tất cả trừ `wifi` và `desktop`. Nó hỏi riêng về `desktop`; còn `wifi` chỉ bật được trong **Chọn từng tối ưu**.

Khi tắt desktop thì không còn phiên đăng nhập active, mà rule polkit mặc định chỉ cho phiên active lưu wifi mới (launcher sẽ báo "Wi-Fi service unavailable"). Vì vậy `desktop` cài thêm `/etc/polkit-1/rules.d/90-cardputer-optimize-wifi.rules`, cho thành viên nhóm `netdev` quét, thêm và kết nối wifi mà không cần phiên đó. Undo sẽ xoá file này.

Vì sao dùng zswap thay zram: zram chỉ là bộ nhớ nén. Khi đầy, mọi trang mới bị swap đi thẳng ra thẻ SD, nên máy khựng trên chính dữ liệu đang dùng; còn cấu hình mặc định chỉ chuyển dữ liệu rảnh trong zram ra thẻ theo lịch. zswap giữ trang mới trong RAM ở dạng nén (zstd, đo được khoảng 3:1) và ghi những trang lâu không dùng nhất ra file swap, nên thứ ra thẻ là thứ ít cần lại nhất. Đo trên một máy sau 14 phút mở Claude Code: ghi ra thẻ 24 MB, đọc lại chỉ 32 KB. Chạy zswap chồng lên zram cũng không tốt hơn: mỗi trang bị nén hai lần mà cả hai lớp vẫn nằm trong RAM.

`swap` không bao giờ đụng vào giai đoạn khởi động sớm. Nó bảo `rpi-swap` không tạo swap (`Mechanism=none`), rồi `cardputer-zswap.timer` bật zswap và `/var/lib/cardputer-optimize/swapfile` 10 giây sau khi khởi động, khi giai đoạn khởi động sớm đã xong. Nếu bước này lỗi máy vẫn lên bình thường, chỉ không có swap. Muốn bỏ qua, tạo một file rỗng tên `no-zswap` trong phân vùng boot của thẻ SD (đọc được từ máy tính nào cũng được). Undo sẽ đưa swap zram mặc định trở lại sau khi khởi động lại.

Vì sao `wifi` là tuỳ chọn: đo trên một máy, tiết kiệm điện Wi-Fi không làm tăng độ trễ SSH thường ngày (vẫn khoảng 10 ms), chỉ thỉnh thoảng gây một lần trễ tới 120 ms. Tắt nó đi thì lần chậm nhất còn 31 ms, nhưng không tiết kiệm RAM hay CPU và tốn pin hơn.

Số đo trên một máy CardputerZero, khi đang mở Claude Code:

| | Trước | Sau |
|---|---|---|
| RAM Linux dùng được | 352 MB | 446 MB |
| RAM còn trống khi Claude Code đang mở | khoảng 79 MB | khoảng 195 MB |

Số của bạn sẽ khác tuỳ những gì đang chạy.

## Claude Code

Menu **Claude Code** cài Node.js 22 và một bản Claude Code đã chỉnh cho máy ít RAM:

| | Bản thường | Bản này |
|---|---|---|
| RAM ở màn hình đầu | 233 MB | khoảng 145 MB |
| Thời gian chạy `claude --version` | 5.6 giây | khoảng 1.5 giây |

Bản này cũng sửa lỗi tự thoát `JavaScript heap out of memory` trong phiên làm việc dài, bằng cách nâng trần bộ nhớ của Node từ khoảng 256 MB lên 640 MB (phần vượt nằm trong swap).

Đăng nhập sau khi cài:

1. Gõ `claude`. Lần chạy đầu mất 10 đến 20 giây.
2. Gõ `/login` rồi nhấn Enter.
3. Mở link hiện ra bằng trình duyệt trên điện thoại hoặc máy tính, đăng nhập, rồi dán mã vào lại.

Mẹo cho máy nhỏ: dùng `/compact` hoặc `/clear` khi hội thoại dài, và tránh mở file rất lớn.

Claude Code là sản phẩm của Anthropic. Bản build ở đây là bản cộng đồng không chính thức; việc sử dụng tuân theo điều khoản của Anthropic. Chỉ có bản cho ARM 64-bit.

## ZeroTerm

[ZeroTerm](https://github.com/xnohat/zeroterm) là terminal siêu nhẹ làm riêng cho màn hình và bàn phím CardputerZero: dùng khoảng 2 MB RAM, 7 cỡ chữ, copy và dán, và mã QR để gửi chữ từ điện thoại sang máy.

Mục **Terminal ZeroTerm** trong menu cài bản mới nhất từ GitHub (file tải về được kiểm tra với mã SHA256 mà GitHub công bố), cập nhật, hoặc gỡ. Cài xong, mở **ZeroTerm** từ launcher; bấm **Fn+H** để xem trợ giúp.

Launcher chỉ đọc danh sách app lúc khởi động, nên toolkit tự khởi động lại launcher sau khi cài hoặc gỡ. Nếu lúc đó ZeroTerm đang mở, toolkit để nguyên launcher, vì khởi động lại sẽ đóng ZeroTerm. Hãy thoát ZeroTerm rồi chạy `systemctl --user restart APPLaunch`, hoặc khởi động lại máy, để icon được cập nhật.

## ZeroBrowser

[ZeroBrowser](https://github.com/xnohat/zerobrowser) là trình duyệt web dùng bàn phím, làm riêng cho CardputerZero. Trang web được vẽ bằng nhân Chromium nên web hiện đại chạy được; bạn di chuyển con trỏ bằng phím hoặc click link bằng cách gõ vài chữ cái, và YouTube phát toàn màn hình có tiếng. Clipboard dùng chung với ZeroTerm.

Mục **Trình duyệt ZeroBrowser** trong menu cài, cập nhật hoặc gỡ nó giống như ZeroTerm. Gói này kéo theo `chromium-headless-shell` và `ffmpeg`, nên lần cài đầu phải tải khá nhiều. Cài xong, mở **ZeroBrowser** từ launcher; bấm **?** để xem mọi phím, **M** để mở menu.

RAM trên máy rất ít: hãy đóng Claude Code và các chương trình nặng khác trước khi lướt web. Gỡ ZeroBrowser vẫn giữ bookmark, lịch sử và đăng nhập trong thư mục home.

## Launcher Alt+Tab

Mục **Launcher có Alt+Tab chuyển app** thay launcher gốc bằng bản build từ [cardputerzero-launcher](https://github.com/xnohat/cardputerzero-launcher), chuyển được giữa các app mà không phải đóng app. **Alt+Tab** (bấm rồi thả) hiện danh sách app đang chạy ở mọi nơi, kể cả trong ZeroTerm; Tab hoặc phím mũi tên để chọn, **Enter** để chuyển, **Del** đóng app đang chọn, **Esc** ẩn danh sách. App bị chuyển đi sẽ tạm dừng và chạy tiếp đúng chỗ cũ.

Launcher được build ngay trên máy bằng `scripts/device_launcher.sh` của repo đó, không cài thêm gói nào. Lần build đầu tải khoảng 440 MB và có thể mất hơn một tiếng, nên hãy cắm sạc. Cài xong launcher khởi động lại, ZeroTerm và menu sẽ đóng theo. **Trả lại launcher gốc** khôi phục chương trình và tài nguyên gốc từ bản sao lưu tạo ở lần cài đầu.

## Gõ tiếng Việt (vnimed)

Mục **Gõ tiếng Việt (vnimed)** cài, cập nhật hoặc gỡ [vnimed](https://github.com/xnohat/vnime), bộ gõ tiếng Việt (Telex hoặc VNI) dùng được ở khắp máy.

- **Alt+Z** bật / tắt tiếng Việt. Khi bật, góc trên bên phải màn hình hiện ô đỏ **VN** (hoặc **VNI**); tắt thì không hiện gì.
- **Alt+K** đổi giữa Telex và VNI.
- **Ctrl+Alt+Backspace** dừng vnimed ngay, bàn phím trở lại như cũ.

Chữ Việt hiện được trong ZeroTerm 0.1.9+ (kể cả Claude Code chạy trong đó), ZeroBrowser 0.1.8+ và launcher Alt+Tab, nên cài hoặc cập nhật thêm mấy mục này. App M5 khác không hiểu chữ Việt: tắt tiếng Việt trước khi dùng. Khi tắt, vnimed không đụng gì tới bàn phím. Hướng dẫn đầy đủ kèm bảng Telex, VNI: [README của vnime](https://github.com/xnohat/vnime/blob/main/README.vi.md).

## Dòng lệnh

Mọi thứ trong menu đều có lệnh tương ứng, dùng cho script:

```bash
sudo ./cardputer-optimize.sh status
sudo ./cardputer-optimize.sh list
sudo ./cardputer-optimize.sh apply recommended     # tất cả trừ wifi và desktop
sudo ./cardputer-optimize.sh apply all
sudo ./cardputer-optimize.sh apply gpu audio
sudo ./cardputer-optimize.sh undo usb
sudo ./cardputer-optimize.sh undo all
sudo ./cardputer-optimize.sh backup
sudo ./cardputer-optimize.sh install-claude        # hoặc: install-claude /đường/dẫn/hoặc/link.tar.gz
sudo ./cardputer-optimize.sh measure-claude
sudo ./cardputer-optimize.sh install-zeroterm      # hoặc: install-zeroterm /đường/dẫn/hoặc/link.deb
sudo ./cardputer-optimize.sh remove-zeroterm
sudo ./cardputer-optimize.sh install-zerobrowser   # hoặc: install-zerobrowser /đường/dẫn/hoặc/link.deb
sudo ./cardputer-optimize.sh remove-zerobrowser
sudo ./cardputer-optimize.sh install-launcher      # build và cài launcher Alt+Tab
sudo ./cardputer-optimize.sh remove-launcher       # trả lại launcher gốc
sudo ./cardputer-optimize.sh install-vnimed        # gõ tiếng Việt (hoặc: install-vnimed /đường/dẫn/hoặc/link.deb)
sudo ./cardputer-optimize.sh remove-vnimed
```

Đặt `CARDPUTER_LANG` là `en`, `vi`, `zh`, `ko` hoặc `ja` để chọn ngôn ngữ cho một lần chạy, ví dụ `sudo CARDPUTER_LANG=vi ./cardputer-optimize.sh status`.

## Bản dịch

Chữ tiếng Anh nằm sẵn trong `cardputer-optimize.sh`. Mỗi ngôn ngữ khác là một file trong [lang/](lang/), ví dụ `lang/vi.sh`, gồm các dòng như:

```bash
TR[main.1]='Xem tình trạng máy'
```

Dòng nào thiếu trong bản dịch sẽ tự dùng tiếng Anh. Muốn thêm ngôn ngữ: chép `lang/vi.sh` thành `lang/<mã>.sh`, dịch phần trong dấu nháy, rồi thêm mã vào `LANGS` ở đầu script. Giữ nguyên `%s` và `\n`.

## An toàn và hoàn tác

- Bộ công cụ ghi nhớ giá trị gốc của mọi thứ nó thay đổi trong `/var/lib/cardputer-optimize`, và lưu bản sao các file thiết lập trước mỗi lần thay đổi trong `/var/lib/cardputer-optimize/backups`.
- Các file nó tạo ra đều có tên `90-cardputer-optimize*`, dễ tìm và xoá bằng tay.
- Nhật ký nằm ở `/var/log/cardputer-optimize.log`.
- Nếu máy không khởi động được sau khi thay đổi, cắm thẻ SD vào máy tính và sửa `config.txt` trong phân vùng boot: đổi `gpu_mem=32` về `gpu_mem=128`. Đây là thiết lập duy nhất được đọc trước khi Linux khởi động.

## Đã thử trên

- M5 CardputerZero, Raspberry Pi Compute Module 0 Rev 1.0, Debian 13 (trixie) arm64, kernel 6.18.

Trên máy khác, bộ công cụ sẽ cảnh báo trước. Thiết lập nào không tồn tại trên hệ thống sẽ hiện `n/a` và được bỏ qua.

## Xử lý sự cố

| Vấn đề | Cách xử lý |
|---|---|
| Menu vỡ chữ hoặc có ký tự lạ | Dùng terminal hỗ trợ UTF-8 và font có đủ ký tự của ngôn ngữ đó, hoặc chuyển menu về English ở mục 11 |
| `whiptail: command not found` | `sudo apt install whiptail` |
| Cắm dây mạng không nhận | `sudo ./cardputer-optimize.sh undo usb` |
| Âm thanh bị trễ | `sudo ./cardputer-optimize.sh undo audio`, rồi khởi động lại |
| Muốn có lại desktop | `sudo ./cardputer-optimize.sh undo desktop`, rồi khởi động lại |
| Claude Code báo `Not logged in` | Chạy `claude` rồi gõ `/login` |
| Cài xong không thấy icon ZeroTerm | Lúc cài ZeroTerm đang mở nên launcher chưa được khởi động lại. Thoát ZeroTerm rồi chạy `systemctl --user restart APPLaunch` |
| Cài vnimed xong có app không nhận phím | Tiếng Việt đang bật (ô đỏ VN góc trên phải) mà app đó không hỗ trợ. Bấm **Alt+Z** để tắt |
| Cài xong không thấy icon ZeroBrowser | Lúc cài ZeroTerm hoặc ZeroBrowser đang mở nên launcher chưa được khởi động lại. Thoát app đó rồi chạy `systemctl --user restart APPLaunch` |
| `apt install` kết thúc bằng `Unit packagekit.service is masked` | Không sao: tối ưu `services` đã tắt PackageKit nên apt báo không gọi được nó. Việc cài đặt vẫn thành công. Muốn hết báo lỗi: `sudo ./cardputer-optimize.sh undo services` |

## Giấy phép

Bộ công cụ (script, bản dịch và tài liệu trong repo này) phát hành theo [giấy phép MIT](LICENSE).

Giấy phép MIT không áp dụng cho bản build Claude Code đính kèm trong các bản phát hành. Claude Code là sản phẩm của Anthropic và theo giấy phép riêng (xem `LICENSE.md` trong file nén).
