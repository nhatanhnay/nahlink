# Nah Link

[Tiếng Việt](README.vi.md)

See your [Nah Center](https://github.com/nhatanhnay/nahcenter) projects from your phone through your own VPS. Nothing to install on the phone, no port to open at home.

Nah Link is a small program that sits in between. Your computer calls out to the VPS and keeps one connection open, your phone opens a web page on the VPS, and Nah Link passes messages between the two. Messages are encrypted with a key that only the phone and the computer have.

No VPS? Use Tailscale, which Nah Center also supports.

## Requirements

- A VPS with Debian 11 or later, or Ubuntu 22.04 or later, and a public IP. The smallest size is enough.
- Port 443 reachable from outside.
- A domain is optional. Without one, the plain IP works.

## Install

On the VPS, replace `203.0.113.5` with its IP, or with a domain that points to it:

```bash
curl -fsSL https://raw.githubusercontent.com/nhatanhnay/nahlink/main/cai.sh | sudo bash -s -- 203.0.113.5
```

At the end it prints a **connection code** that looks like `https://address#key`. Your VPS generates it and shows it once. Keep it secret like a password.

In Nah Center:

1. Click **View on your phone**, **Turn on remote view**, then **My VPS**.
2. Paste the connection code and click **Connect**.
3. Scan the QR code with your phone.

### If the VPS already runs a website

The command leaves it alone, including sites in Docker.

- **The site only uses port 80:** Nah Link takes port 443 and there is nothing else to do.
- **The site also uses port 443:** the command only installs Nah Link on `127.0.0.1:4875` and prints nginx and Caddy settings for you to add. Use a subdomain in that case, such as `link.example.com`.

### What it adds to the VPS

- `/opt/nah-link` and a `nah-link` service that runs as its own user with no other rights.
- `nah-link-update`, which checks for a new version every hour.
- Node.js from the Debian or Ubuntu repository, if it is missing.
- Caddy from its official repository for https, if port 443 is free. A plain IP uses a 6-day Let's Encrypt certificate that Caddy renews by itself.

## Update, change the key, remove

- **Update:** automatic. Every hour the VPS checks this repo for a new `link.js`, gives it a trial run and only then switches. If the new version is broken, it keeps the old one. The connection code stays the same.
- **Turn automatic updates off:** replace the address at the end with `--no-update`, or `--update` to turn them on again. While they are off, run the install command again to update.
- **See what it did:** `journalctl -u nah-link-update`.
- **Change the key:** replace the address at the end with `--new-key`, then paste the new code into Nah Center.
- **Remove:** replace the address at the end with `--remove`.

Automatic updates only replace `link.js`, which runs as a user with no other rights. They never run `cai.sh` as root. If a version needs a reinstall, the log says so. Leaving them on means you trust what is published in this repo.

The phone page comes from Nah Center, so it updates together with Nah Center.

## What the VPS can see

- **It sees:** the IP addresses of your computer and phone, when they connect, and the size of each message.
- **It doesn't see:** project names, session names, status, conversations, commands, files or pairing codes. Nah Link keeps no log and stores no messages.
- **The limit:** the phone loads its web page from the VPS. Someone with root on the VPS, or with your connection code, could swap that page for one that reads what you open on the phone. So install it only on your own VPS, and change the key if the code ever leaks.

The phone can only read until you turn on **Let it answer and approve** for that device in Nah Center on your computer. Once it is on, a swapped page could also send messages and approve commands in your sessions, which means running commands on your computer. If that is too much for this VPS, leave it off, or connect with Tailscale, where the page comes straight from your computer.

A stranger who opens the address sees only a box for a pairing code. Pairing codes have 12 letters and digits, work once and expire after 5 minutes.

## Source

`link.js` is the whole program and needs no libraries. `cai.sh` is the installer. To run the checks: `node thu.js`. The encryption is in Nah Center, in `src/satellite/link.js` and `src/satellite/web/app.js`.

[MIT](LICENSE) licence.
