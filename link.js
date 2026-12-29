'use strict';
// Nah Link: trung gian giữa Nah Center và điện thoại, chạy trên VPS. Máy tính tự gọi ra đây và giữ một đường nối; điện thoại gửi gì thì chuyển về đó, có trả lời thì đưa lại.
// Tin nhắn hai chiều được mã hóa bằng khóa chỉ điện thoại và máy tính có, nên ở đây chỉ thấy chuỗi đã mã hóa. Không ghi nhật ký, không lưu tin nhắn.
// Viết cho Node.js 12 trở lên (bản có sẵn trong Ubuntu 22.04), không cần thư viện nào.
//   node link.js              chạy, nghe ở 127.0.0.1:4875; Caddy hay nginx đứng trước lo https
//   node link.js --khoa-moi   tạo khóa nối mới và in ra, khóa cũ hết dùng được
// can-ban-cai: 2      (số BAN nhỏ nhất của cai.sh mà file này cần; tăng lên thì VPS cài bản cũ hơn sẽ không tự cập nhật mà báo cần chạy lại lệnh cài)
const http = require('http'), fs = require('fs'), path = require('path'), crypto = require('crypto');
const DATA = process.env.NAH_LINK_DATA || path.join(__dirname, 'data'), PORT = Number(process.env.PORT) || 4875, HOST = process.env.HOST || '127.0.0.1';
const KEY = path.join(DATA, 'khoa.json'), PAGE = path.join(DATA, 'trang.json');
const sha = s => crypto.createHash('sha256').update(s).digest('hex');
const read = f => { try { return JSON.parse(fs.readFileSync(f, 'utf8')); } catch (e) { return null; } };
const write = (f, o) => { fs.mkdirSync(DATA, { recursive: true }); fs.writeFileSync(f + '.moi', JSON.stringify(o), { mode: 0o600 }); fs.renameSync(f + '.moi', f); };

if (process.argv.includes('--khoa-moi')) { const k = crypto.randomBytes(24).toString('hex'); write(KEY, { hash: sha(k) }); console.log(k); process.exit(0); }

const WAIT = Number(process.env.NAH_LINK_WAIT) || 25000, PING = 20000, MAX = 16000, ROOMS = 8, HOLD = 40;      // HOLD: số tin đang đợi trả lời, tính cho mỗi máy tính
const HEAD = {
  'Content-Security-Policy': "default-src 'none'; script-src 'self'; style-src 'self'; img-src 'self'; connect-src 'self'; manifest-src 'self'; worker-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'",
  'X-Content-Type-Options': 'nosniff', 'Referrer-Policy': 'no-referrer', 'Cross-Origin-Resource-Policy': 'same-origin', 'X-Robots-Tag': 'noindex', 'Strict-Transport-Security': 'max-age=31536000',
};
const rooms = new Map();      // máy tính đang nối: mã phòng -> { res, wait: Map(số thứ tự -> trả lời cho điện thoại) }
let page = read(PAGE), n = 0;
const send = (r, status, o) => { if (r.headersSent) return; r.writeHead(status, Object.assign({}, HEAD, { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' })); r.end(JSON.stringify(o)); };
const body = (q, max) => new Promise((yes, no) => {
  const l = []; let size = 0; q.on('data', d => { size += d.length; if (size > max) { no(new Error('413')); q.destroy(); } else l.push(d); });
  q.on('end', () => { try { yes(JSON.parse(Buffer.concat(l).toString('utf8') || '{}')); } catch (e) { no(e); } }); q.on('error', no);
});

// mỗi địa chỉ được gửi dồn 60 tin, rồi 2 tin mỗi giây; điện thoại đang mở trang chỉ cần chừng nửa tin mỗi giây. Chỉ giữ trong bộ nhớ.
const seen = new Map();
const from = q => { const s = q.socket.remoteAddress || '', f = String(q.headers['x-forwarded-for'] || '').split(',').pop().trim(); return /^(::ffff:)?127\.|^::1$/.test(s) && f ? f : s; };
function tooMany(q) { const k = from(q).replace(/^((?:[0-9a-f]*:){4}).*$/i, '$1'), now = Date.now(), b = seen.get(k) || { left: 60, at: now }; b.left = Math.min(60, b.left + (now - b.at) / 500); b.at = now; seen.set(k, b); if (b.left < 1) return true; b.left--; return false; }
setInterval(() => { const old = Date.now() - 60000; for (const [k, b] of seen) if (b.at < old) seen.delete(k); }, 30000).unref();

const owner = q => { const k = read(KEY), got = /^Bearer (\w+)$/.exec(q.headers.authorization || ''); return !!k && !!got && crypto.timingSafeEqual(Buffer.from(sha(got[1])), Buffer.from(k.hash)); };
function drop(id, room) { if (rooms.get(id) === room) rooms.delete(id); clearInterval(room.ping); for (const r of room.wait.values()) send(r, 503, { off: true }); room.wait.clear(); room.res.end(); }

async function answer(q, r) {
  const url = q.url.split('?')[0], post = q.method === 'POST';
  if (url.startsWith('/pc/')) {      // từ Nah Center, phải có khóa nối
    if (tooMany(q) && !owner(q)) return send(r, 429, {});
    if (!owner(q)) return send(r, 401, { nahLink: true });
    const id = String(q.headers['x-room'] || ''), room = rooms.get(id); if (!/^[a-z0-9]{8,32}$/.test(id)) return send(r, 400, {});
    if (!post && url === '/pc/nghe') {      // giữ mở, mỗi dòng một tin
      if (room) drop(id, room); if (rooms.size >= ROOMS) return send(r, 409, {});
      r.writeHead(200, { 'Content-Type': 'application/x-ndjson', 'Cache-Control': 'no-store', 'X-Accel-Buffering': 'no' });
      const me = { res: r, wait: new Map() }; rooms.set(id, me); me.ping = setInterval(() => r.write('\n'), PING); r.on('close', () => drop(id, me)); r.on('error', () => {}); r.write(JSON.stringify({ nahLink: 2, page: page && page.hash }) + '\n'); return;
    }
    if (post && url === '/pc/dap') { const { i, m } = await body(q, 1300000), to = room && room.wait.get(i); if (to) { room.wait.delete(i); send(to, 200, { m }); } return send(r, 200, {}); }
    if (post && url === '/pc/trang') {      // trang cho điện thoại do Nah Center đưa lên, nên cập nhật Nah Center là trang mới theo, và máy tính tắt thì trang vẫn mở được
      const p = await body(q, 1500000); if (!p || typeof p.hash !== 'string' || !p.files || !p.files['/']) return send(r, 400, {}); write(PAGE, p); page = p; return send(r, 200, {});
    }
    return send(r, 404, {});
  }
  if (post && url === '/may') {      // từ điện thoại
    if (tooMany(q)) return send(r, 429, {}); if (!/^application\/json/.test(q.headers['content-type'] || '')) return send(r, 403, {});
    const { r: id, m } = await body(q, MAX); if (typeof m !== 'string') return send(r, 400, {});
    // gõ mã bằng tay thì điện thoại chưa biết mã phòng: chỉ có một máy tính đang nối thì là máy đó
    const room = id ? rooms.get(String(id)) : rooms.size === 1 ? rooms.values().next().value : null; if (!room) return send(r, 503, { off: true }); if (room.wait.size >= HOLD) return send(r, 429, {});
    const i = ++n, t = setTimeout(() => { if (room.wait.delete(i)) send(r, 504, { off: true }); }, WAIT); room.wait.set(i, r); r.on('close', () => { clearTimeout(t); room.wait.delete(i); }); room.res.write(JSON.stringify({ i, m }) + '\n'); return;
  }
  if (q.method !== 'GET' && q.method !== 'HEAD') return send(r, 404, {});
  if (!page) { r.writeHead(url === '/' ? 200 : 404, Object.assign({}, HEAD, { 'Content-Type': 'text/plain; charset=utf-8' })); return r.end(url === '/' ? 'Nah Link đang chạy. Nối Nah Center vào đây trước.\nNah Link is running. Connect Nah Center to it first.\n' : ''); }
  const f = Object.prototype.hasOwnProperty.call(page.files, url) && page.files[url]; if (!f) return send(r, 404, {});
  // Nah Center ghi kèm trang được phép làm gì (hiện ảnh, chạy file HTML trong khung tách riêng)
  const csp = typeof f.csp === 'string' && /^[\x20-\x7e]{1,1500}$/.test(f.csp) ? { 'Content-Security-Policy': f.csp } : {};
  r.writeHead(200, Object.assign({}, HEAD, csp, { 'Content-Type': f.type, 'Cache-Control': 'no-cache' })); r.end(q.method === 'HEAD' ? undefined : Buffer.from(f.data, 'base64'));
}
const s = http.createServer((q, r) => { answer(q, r).catch(e => send(r, e.message === '413' ? 413 : 400, {})); });
s.maxConnections = 500; s.keepAliveTimeout = 65000; s.headersTimeout = 70000;
s.on('error', e => { console.error(e.code === 'EADDRINUSE' ? `Cổng ${PORT} đang có chương trình khác dùng.` : e.message); process.exit(1); });
s.listen(PORT, HOST, () => console.log(`Nah Link nghe ở ${HOST}:${PORT}`));
for (const x of ['SIGTERM', 'SIGINT']) process.on(x, () => { for (const [id, room] of rooms) drop(id, room); s.close(); setTimeout(() => process.exit(0), 200); });
