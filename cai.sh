#!/usr/bin/env bash
# Cài Nah Link lên VPS chạy Debian hoặc Ubuntu.
#   sudo bash cai.sh link.tenmien.com      có tên miền (hoặc tên miền phụ) đã trỏ về VPS
#   sudo bash cai.sh 203.0.113.5           không có tên miền, dùng thẳng địa chỉ IP
#   sudo bash cai.sh --new-key             đổi khóa nối, máy tính phải nối lại (cũng là --khoa-moi)
#   sudo bash cai.sh --no-update           thôi tự cập nhật; --update để bật lại
#   sudo bash cai.sh --remove              gỡ Nah Link (cũng là --go)
# Thêm --vi ở đầu thì in bằng tiếng Việt, không thì tiếng Anh.
# Trang web nào đang chạy sẵn thì để yên. Nó chỉ giữ cổng 80 thì Nah Link dùng riêng cổng 443; nó giữ cả 443 thì chỉ in ra đoạn cần thêm vào đó, không tự sửa.
set -euo pipefail
# bọc trong một hàm: tải chưa đủ file thì không chạy dòng nào, và lệnh con không đọc nhầm phần còn lại của script
main() {
SRC=${NAH_LINK_SRC:-https://raw.githubusercontent.com/nhatanhnay/nahlink/main}
BAN=2      # tăng khi link.js mới cần cai.sh mới, xem dòng can-ban-cai ở đầu link.js
APP=/opt/nah-link; DATA=/var/lib/nah-link; UNIT=/etc/systemd/system/nah-link.service; UP=/etc/systemd/system/nah-link-update; CADDY=/etc/caddy/Caddyfile; MARK='# nah-link: file này do cai.sh ghi'; PORT=4875
VI=0; if [ "${1:-}" = --vi ]; then VI=1; shift; fi
# noi "câu tiếng Việt" "English sentence"
chon() { if [ $VI = 1 ]; then printf '%s\n' "$1"; else printf '%s\n' "${2-$1}"; fi; }; noi() { chon "$@"; }; thoi() { chon "Dừng: $1" "Stopped: $2" >&2; exit 1; }
case "${1:-}" in --new-key) set -- --khoa-moi;; --remove) set -- --go;; esac
[ "$(id -u)" = 0 ] || thoi 'chạy bằng sudo.' 'run this with sudo.'
cua_minh() { [ -f "$CADDY" ] && grep -qF "$MARK" "$CADDY"; }

if [ "${1:-}" = --go ]; then
  systemctl disable --now nah-link-update.timer 2>/dev/null || true; systemctl disable --now nah-link 2>/dev/null || true; rm -f "$UNIT" "$UP.service" "$UP.timer"; systemctl daemon-reload; rm -rf /opt/nah-link /var/lib/nah-link; if id nah-link >/dev/null 2>&1; then userdel nah-link 2>/dev/null || { sleep 1; userdel nah-link 2>/dev/null || true; }; fi
  if cua_minh; then systemctl disable --now caddy 2>/dev/null || true; rm -f "$CADDY"; noi 'Đã tắt Caddy vì nó chỉ phục vụ Nah Link. Muốn gỡ hẳn: sudo apt remove caddy' 'Caddy was only serving Nah Link, so it is now off. To remove it too: sudo apt remove caddy'; fi
  noi 'Đã gỡ Nah Link.' 'Nah Link is removed.'; exit 0
fi
khoa_moi() { (cd / && runuser -u nah-link -- env NAH_LINK_DATA="$DATA" /usr/bin/node "$APP/link.js" --khoa-moi); }
if [ "${1:-}" = --khoa-moi ]; then
  [ -f "$APP/dia-chi" ] || thoi 'chưa cài Nah Link.' 'Nah Link is not installed.'; K=$(khoa_moi); systemctl restart nah-link; noi 'Mã nối mới, dán vào Nah Center. Mã cũ hết dùng được:' 'New connection code, paste it into Nah Center. The old one no longer works:'; noi ''; noi "  https://$(cat "$APP/dia-chi")#$K"; exit 0
fi

case "${1:-}" in --no-update|--update)
  [ -f "$UP.timer" ] || thoi 'chưa có phần tự cập nhật. Chạy lại lệnh cài trước.' 'automatic updates are not installed. Run the install command first.'
  if [ "$1" = --no-update ]; then : > "$APP/khong-cap-nhat"; systemctl disable --now nah-link-update.timer >/dev/null 2>&1; noi 'Đã tắt tự cập nhật.' 'Automatic updates are off.'
  else rm -f "$APP/khong-cap-nhat"; systemctl enable --now nah-link-update.timer >/dev/null 2>&1; noi 'Đã bật tự cập nhật.' 'Automatic updates are on.'; fi; exit 0;;
esac

A=${1:-}; IP=0
if [[ $A =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]]; then IP=1; elif ! [[ $A =~ ^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$ ]]; then thoi 'thiếu địa chỉ. Ghi thêm ở cuối lệnh tên miền đã trỏ về VPS, hoặc IP của VPS, ví dụ 203.0.113.5' 'no address. End the command with a domain that points to this VPS, or with its IP, for example 203.0.113.5'; fi
command -v apt-get >/dev/null && command -v systemctl >/dev/null || thoi 'bản này chỉ cài tự động trên Debian và Ubuntu.' 'this installer only supports Debian and Ubuntu.'
if [ $IP = 0 ] && ! getent ahosts "$A" >/dev/null; then thoi "$A chưa trỏ về đâu. Thêm bản ghi A về IP của VPS rồi chạy lại." "$A does not point anywhere yet. Add an A record with the IP of this VPS, then run this again."; fi

# 1. Node.js
co_node() { [ -x /usr/bin/node ] && [ "$(/usr/bin/node -p 'process.versions.node.split(".")[0]')" -ge 12 ]; }
if ! co_node; then noi 'Cài Node.js…' 'Installing Node.js…'; apt-get update -qq; DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends nodejs >/dev/null; co_node || thoi 'Node.js trong kho của máy này cũ quá, cần từ bản 12.' 'the Node.js in the package repository is too old, version 12 or later is needed.'; fi

# 2. Nah Link: một file, chạy bằng người dùng riêng không có quyền gì khác
id nah-link >/dev/null 2>&1 || useradd --system --home-dir "$DATA" --shell /usr/sbin/nologin nah-link
install -d -m 755 "$APP"; install -d -m 700 -o nah-link -g nah-link "$DATA"
if [ -d "$SRC" ]; then cp "$SRC/link.js" "$APP/link.js.moi"; else curl -fsSL "$SRC/link.js" -o "$APP/link.js.moi"; fi
mv "$APP/link.js.moi" "$APP/link.js"; chmod 644 "$APP/link.js"; printf '%s' "$A" > "$APP/dia-chi"
cat > "$UNIT" <<U
[Unit]
Description=Nah Link
After=network.target

[Service]
User=nah-link
Environment=PORT=$PORT NAH_LINK_DATA=$DATA
ExecStart=/usr/bin/node $APP/link.js
Restart=always
RestartSec=3
MemoryMax=200M
NoNewPrivileges=yes
ProtectSystem=strict
ProtectHome=yes
PrivateTmp=yes
PrivateDevices=yes
ReadWritePaths=$DATA

[Install]
WantedBy=multi-user.target
U
# chua-in: lần trước hỏng giữa chừng nên khóa chưa kịp in ra, tạo lại
K=; if [ ! -f "$DATA/khoa.json" ] || [ -f "$APP/chua-in" ]; then : > "$APP/chua-in"; K=$(khoa_moi); fi
systemctl daemon-reload; systemctl enable nah-link >/dev/null 2>&1; systemctl restart nah-link

# 3. Tự cập nhật: mỗi giờ xem link.js trên GitHub có đổi không. Chỉ thay file này, vốn chạy bằng người dùng nah-link; không bao giờ tự chạy cai.sh.
echo $BAN > "$APP/ban-cai"
cat > "$APP/cap-nhat.sh" <<'U'
#!/usr/bin/env bash
# do cai.sh ghi. Xem nhật ký: journalctl -u nah-link-update
set -uo pipefail
SRC=${NAH_LINK_SRC:-https://raw.githubusercontent.com/nhatanhnay/nahlink/main}; APP=/opt/nah-link; T=$(mktemp -d); chmod 755 "$T"; trap 'rm -rf "$T"' EXIT; NEW=$T/link.js
thu() { curl -s --noproxy '*' -m 3 -H 'X-Room: thu-cap-nhat' "http://127.0.0.1:$1/pc/nghe" | grep -q '"nahLink":true'; }      # chưa đưa khóa thì đúng ra phải bị từ chối bằng câu này
doi() { local i; for i in 1 2 3 4 5 6 7 8 9 10; do sleep 0.5; thu "$1" && return 0; done; return 1; }
bo() { sha256sum < "$NEW" > "$APP/ban-hong"; echo "$1"; exit 0; }
if [ -d "$SRC" ]; then cp "$SRC/link.js" "$NEW"; else curl -fsSL --proto '=https' -m 30 --retry 2 "$SRC/link.js" -o "$NEW"; fi || { echo 'Chưa tải được, lần sau thử lại. / Could not download, will try again.'; exit 0; }
cmp -s "$NEW" "$APP/link.js" && exit 0
[ "$(sha256sum < "$NEW")" = "$(cat "$APP/ban-hong" 2>/dev/null)" ] && exit 0      # bản này đã thử và hỏng, đợi bản khác
CAN=$(sed -n 's/^\/\/ can-ban-cai: \([0-9][0-9]*\).*/\1/p' "$NEW" | head -1)
[ -n "$CAN" ] || bo 'File tải về không phải Nah Link, giữ bản đang chạy. / The download is not Nah Link, keeping the current version.'
[ "$CAN" -le "$(cat "$APP/ban-cai")" ] || { echo 'Bản mới cần chạy lại lệnh cài, xem README của nahlink. / The new version needs the install command to be run again, see the nahlink README.'; exit 0; }
# chạy thử bản mới bằng người dùng nah-link, ở cổng khác, với dữ liệu trống
chmod 644 "$NEW"; install -d -o nah-link -g nah-link "$T/d"; P=$((20000 + RANDOM % 20000)); cd /
runuser -u nah-link -- env PORT=$P NAH_LINK_DATA="$T/d" /usr/bin/node "$NEW" >/dev/null 2>&1 & K=$!; doi $P; OK=$?; pkill -u nah-link -f "$NEW"; wait $K 2>/dev/null
[ $OK = 0 ] || bo 'Bản mới chạy thử không được, giữ bản đang chạy. / The new version failed its trial run, keeping the current one.'
cp "$APP/link.js" "$APP/link.js.cu"; install -m 644 "$NEW" "$APP/link.js.moi"; mv "$APP/link.js.moi" "$APP/link.js"; systemctl restart nah-link
if doi 4875; then rm -f "$APP/ban-hong"; echo 'Đã cập nhật Nah Link. / Nah Link is updated.'; else mv "$APP/link.js.cu" "$APP/link.js"; systemctl restart nah-link; doi 4875; bo 'Bản mới không trả lời, đã quay về bản cũ. / The new version did not answer, went back to the old one.'; fi
U
chmod 755 "$APP/cap-nhat.sh"; rm -f "$APP/ban-hong"
cat > "$UP.service" <<U
[Unit]
Description=Nah Link update
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=$APP/cap-nhat.sh
TimeoutStartSec=5min
ProtectSystem=strict
ProtectHome=yes
PrivateTmp=yes
ReadWritePaths=$APP
U
cat > "$UP.timer" <<U
[Unit]
Description=Nah Link update, every hour

[Timer]
OnCalendar=hourly
RandomizedDelaySec=15min
Persistent=true

[Install]
WantedBy=timers.target
U
systemctl daemon-reload; if [ -f "$APP/khong-cap-nhat" ]; then systemctl disable --now nah-link-update.timer >/dev/null 2>&1 || true; else systemctl enable --now nah-link-update.timer >/dev/null 2>&1; fi

# 4. https
ai() { ss -ltnpH "sport = :$1" | grep -o 'users:(("[^"]*' | cut -d'"' -f2 | sort -u | tr '\n' ' ' || true; }      # chương trình đang giữ cổng này
trong() { local b; b=$(ai "$1"); [ -z "$(ss -ltnH "sport = :$1")" ] || { cua_minh && [ "$b" = "caddy " ]; }; }
if trong 443; then
  CHI443=0; trong 80 || { CHI443=1; b80=$(ai 80); noi "Cổng 80 đang có ${b80% } dùng, để yên. Nah Link chỉ dùng cổng 443." "${b80% } already uses port 80 and stays as it is. Nah Link uses only port 443."; }
  if ! command -v caddy >/dev/null; then
    noi 'Cài Caddy để có https…' 'Installing Caddy for https…'; DEBIAN_FRONTEND=noninteractive apt-get install -y -qq curl gpg debian-keyring debian-archive-keyring apt-transport-https >/dev/null 2>&1 || DEBIAN_FRONTEND=noninteractive apt-get install -y -qq curl gpg ca-certificates >/dev/null
    curl -1sLf https://dl.cloudsmith.io/public/caddy/stable/gpg.key | gpg --dearmor --yes -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
    curl -1sLf https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt > /etc/apt/sources.list.d/caddy-stable.list; chmod o+r /usr/share/keyrings/caddy-stable-archive-keyring.gpg /etc/apt/sources.list.d/caddy-stable.list
    # gói Caddy cài xong là tự chạy với file mẫu và giành cổng 80; khóa dịch vụ lại tới khi ghi xong cấu hình của mình
    systemctl mask caddy >/dev/null 2>&1 || true; trap 'systemctl unmask caddy >/dev/null 2>&1 || true' EXIT
    apt-get update -qq; DEBIAN_FRONTEND=noninteractive apt-get install -y -qq caddy >/dev/null
    systemctl unmask caddy >/dev/null 2>&1 || true; trap - EXIT; systemctl daemon-reload
  elif [ -f "$CADDY" ] && ! cua_minh; then cp "$CADDY" "$CADDY.truoc-nah-link"; noi "Caddy có sẵn nhưng đang tắt. File cũ giữ ở $CADDY.truoc-nah-link" "Caddy was installed but not running. Its old file is kept at $CADDY.truoc-nah-link"; fi
  mkdir -p /etc/caddy
  # CHI443: không mở cổng 80, xin chứng chỉ ngay trên cổng 443
  { printf '%s\n' "$MARK"
    if [ $IP = 1 ] || [ $CHI443 = 1 ]; then printf '{\n'; [ $IP = 0 ] || printf '\tdefault_sni %s\n' "$A"; [ $CHI443 = 0 ] || printf '\tauto_https disable_redirects\n'; printf '}\n'; fi
    printf '%s {\n' "$A"
    if [ $IP = 1 ] || [ $CHI443 = 1 ]; then printf '\ttls {\n\t\tissuer acme {\n'; [ $IP = 0 ] || printf '\t\t\tprofile shortlived\n'; [ $CHI443 = 0 ] || printf '\t\t\tdisable_http_challenge\n'; printf '\t\t}\n\t}\n'; fi
    printf '\treverse_proxy 127.0.0.1:%s {\n\t\tflush_interval -1\n\t}\n}\n' "$PORT"; } > "$CADDY.moi"
  caddy validate --adapter caddyfile --config "$CADDY.moi" >/dev/null 2>&1 || thoi "bản Caddy trên máy này không hiểu cấu hình, xem $CADDY.moi. Chứng chỉ cho IP cần Caddy mới, từ kho của caddyserver.com." "this version of Caddy does not accept the configuration, see $CADDY.moi. A certificate for an IP needs a recent Caddy, from the caddyserver.com repository."
  mv "$CADDY.moi" "$CADDY"; chmod 644 "$CADDY"; systemctl enable caddy >/dev/null 2>&1; systemctl restart caddy
  if command -v ufw >/dev/null && ufw status 2>/dev/null | grep -q '^Status: active'; then [ $CHI443 = 1 ] || ufw allow 80/tcp >/dev/null; ufw allow 443/tcp >/dev/null; noi 'Đã mở cổng cho https trong ufw.' 'Opened the https port in ufw.'; fi
else
  ban=$(ai 443); ban=${ban% }; noi "Cổng 443 đang có $ban dùng nên giữ nguyên. Thêm một trong hai đoạn này vào đó:" "$ban already uses port 443, so nothing there was changed. Add one of these to it:"; noi ''
  [ $IP = 0 ] || { noi 'Bạn đang dùng IP. Khi đã có trang web chạy sẵn thì nên dùng một tên miền phụ, dễ lấy chứng chỉ hơn nhiều.' 'You gave an IP. With a website already here, a subdomain is much easier to get a certificate for.'; noi ''; }
  cat <<U
  nginx:
    server {
      listen 443 ssl; server_name $A;
      # ssl_certificate, ssl_certificate_key: certbot --nginx -d $A
      location / { proxy_pass http://127.0.0.1:$PORT; proxy_http_version 1.1; proxy_buffering off; proxy_read_timeout 1h; client_max_body_size 2m; access_log off;
                   proxy_set_header Host \$host; proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for; }
    }

  Caddy:
    $A {
      reverse_proxy 127.0.0.1:$PORT {
        flush_interval -1
      }
    }

U
fi
[ -f "$APP/khong-cap-nhat" ] || noi 'Mỗi giờ VPS tự xem Nah Link có bản mới không. Không muốn thì chạy lại với --no-update.' 'The VPS checks for a new Nah Link version every hour. To turn that off, run this again with --no-update.'
noi 'Xong. Nhà cung cấp VPS có tường lửa riêng thì mở cổng 443 ở đó, và cổng 80 nếu còn trống.' 'Done. If your VPS provider has its own firewall, open port 443 there, and port 80 if it is free.'
if [ -n "$K" ]; then noi 'Mã nối, dán vào Nah Center (Xem trên điện thoại, VPS của tôi). Giữ kín như mật khẩu:' 'Your connection code, paste it into Nah Center (View on your phone, My VPS). Keep it secret like a password:'; noi ''; noi "  https://$A#$K"; rm -f "$APP/chua-in"; else noi 'Mã nối vẫn như cũ. Quên mất thì chạy lại với --new-key.' 'Your connection code has not changed. If you lost it, run this again with --new-key.'; fi
}
main "$@" </dev/null
