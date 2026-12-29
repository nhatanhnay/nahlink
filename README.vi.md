# Nah Link

[English](README.md)

Xem các project trong [Nah Center](https://github.com/nhatanhnay/nahcenter) từ điện thoại qua VPS của chính bạn. Điện thoại không phải cài gì, nhà không phải mở cổng nào.

Nah Link là một chương trình nhỏ đứng giữa: máy tính gọi ra VPS và giữ một đường nối, điện thoại mở trang web trên VPS, Nah Link chuyển tin qua lại. Tin được mã hóa bằng khóa chỉ điện thoại và máy tính có.

Không có VPS thì dùng Tailscale, có sẵn trong Nah Center.

## Cần có

- VPS chạy Debian 11 trở lên hoặc Ubuntu 22.04 trở lên, có IP công khai. Máy nhỏ nhất cũng đủ.
- Cổng 443 mở được từ ngoài.
- Tên miền thì có cũng được, không có thì dùng thẳng IP.

## Cài

Trên VPS, thay `203.0.113.5` bằng IP của VPS, hoặc bằng tên miền đã trỏ về đó:

```bash
curl -fsSL https://raw.githubusercontent.com/nhatanhnay/nahlink/main/cai.sh | sudo bash -s -- --vi 203.0.113.5
```

Cuối cùng nó in ra một **mã nối** dạng `https://địa-chỉ#khóa`. Mã này do VPS của bạn tự tạo, chỉ in một lần. Giữ kín như mật khẩu.

Trong Nah Center:

1. Bấm **Xem trên điện thoại**, **Bật xem từ xa**, rồi **VPS của tôi**.
2. Dán mã nối, bấm **Nối**.
3. Quét mã QR bằng điện thoại.

### VPS đang chạy trang web khác

Lệnh trên không đụng vào web đang chạy, kể cả web trong Docker.

- **Web chỉ dùng cổng 80:** Nah Link dùng riêng cổng 443, không cần làm gì thêm.
- **Web dùng cả cổng 443:** lệnh chỉ cài Nah Link ở `127.0.0.1:4875` rồi in ra đoạn cấu hình nginx và Caddy để bạn tự thêm. Trường hợp này nên dùng một tên miền phụ, ví dụ `link.tenmien.com`.

### Nó thêm gì lên VPS

- `/opt/nah-link` và dịch vụ `nah-link`, chạy bằng người dùng riêng không có quyền gì khác.
- `nah-link-update`, mỗi giờ xem có bản mới không.
- Node.js từ kho của Debian hay Ubuntu, nếu chưa có.
- Caddy từ kho chính thức của nó để có https, nếu cổng 443 còn trống. Địa chỉ IP dùng chứng chỉ 6 ngày của Let's Encrypt, Caddy tự gia hạn.

## Cập nhật, đổi khóa, gỡ

- **Cập nhật:** tự động. Mỗi giờ VPS xem repo này có `link.js` mới không, chạy thử, rồi mới thay. Bản mới hỏng thì nó giữ bản cũ. Mã nối giữ nguyên.
- **Tắt tự cập nhật:** thay địa chỉ ở cuối lệnh bằng `--no-update`, bật lại bằng `--update`. Khi tắt thì muốn cập nhật cứ chạy lại lệnh cài.
- **Xem đã cập nhật chưa:** `journalctl -u nah-link-update`.
- **Đổi khóa:** thay địa chỉ ở cuối lệnh bằng `--new-key`, rồi dán mã mới vào Nah Center.
- **Gỡ:** thay địa chỉ ở cuối lệnh bằng `--remove`.

Tự cập nhật chỉ thay `link.js`, file chạy bằng người dùng không có quyền gì khác. Nó không tự chạy `cai.sh` bằng quyền root; bản nào cần cài lại thì nhật ký sẽ ghi. Bật tự cập nhật nghĩa là bạn tin những gì được đưa lên repo này.

Trang trên điện thoại do Nah Center đưa lên, nên cập nhật Nah Center là trang mới theo.

## VPS thấy được gì

- **Thấy:** IP của máy tính và điện thoại, lúc nào có nối, cỡ của từng tin.
- **Không thấy:** tên project, tên phiên, trạng thái, hội thoại, câu lệnh, file, mã ghép. Nah Link cũng không ghi nhật ký và không lưu tin nào.
- **Giới hạn:** trang web trên điện thoại được tải từ VPS. Ai chiếm được quyền root trên VPS, hoặc có mã nối của bạn, thì có thể thay trang đó bằng trang đọc trộm những gì bạn mở trên điện thoại. Vì vậy chỉ cài lên VPS của chính bạn, và đổi khóa nếu lỡ lộ mã nối.

Điện thoại chỉ đọc được, cho tới khi bạn bật **Cho trả lời và duyệt** cho thiết bị đó trong Nah Center trên máy tính. Bật rồi thì trang bị thay cũng có thể nhắn tin và duyệt lệnh trong phiên của bạn, tức là chạy được lệnh trên máy tính của bạn. Thấy không yên tâm với VPS này thì cứ để tắt, hoặc nối bằng Tailscale, vì khi đó trang đến thẳng từ máy tính của bạn.

Người lạ mở địa chỉ này chỉ thấy ô nhập mã. Mã ghép dài 12 chữ và số, dùng một lần, hết hạn sau 5 phút.

## Mã nguồn

`link.js` là toàn bộ chương trình, không cần thư viện. `cai.sh` là phần cài. Chạy thử: `node thu.js`. Phần mã hóa nằm ở Nah Center, trong `src/satellite/link.js` và `src/satellite/web/app.js`.

Giấy phép [MIT](LICENSE).
