```
  ____   _____   ______  _   _   _____   ______  _   _  
 / __ \ |  __ \ |  ____|| \ | | |  __ \ |  ____|| \ | | 
| |  | || |__) || |__   |  \| | | |__) || |__   |  \| | 
| |  | ||  ___/ |  __|  | |\  | |  ___/ |  __|  | |\  | 
| |__| || |     | |____ | | \_| | |     | |____ | | \_| 
 \____/ |_|     |______||_|  \_||_|     |______||_|  \_|
```

# OpenPen v1.2.0

**A colorful terminal security-testing & awareness toolkit for Termux and real Linux PCs.**

> ## ⚠️ USE WITH YOUR OWN DEVICE ONLY — OR ONLY IF YOU HAVE EXPLICIT WRITTEN PERMISSION
>
> OpenPen is built for lawful education, CTFs, your own hardware/lab, and
> authorized security assessments. Every active module requires you to type
> `I HAVE PERMISSION`, and the confirmation is logged with a UTC timestamp.
> Unauthorized scanning, deauthentication, password testing, load testing or
> social-engineering simulation can break laws and ISP terms. You are solely
> responsible for how you use this tool.

---

## Install on a real Linux PC

Works on Debian/Ubuntu (`apt`), Fedora/RHEL (`dnf`), Arch (`pacman`) and openSUSE (`zypper`):

```bash
git clone https://github.com/xdguyissocoo/OpenPen.git
cd OpenPen
bash install.sh
```

The installer asks for **user-local** (`~/.local/bin`, no root needed) or
**system-wide** (`/usr/local/bin`, uses `sudo`), installs core packages
(`git`, `python3`, `curl`, `figlet`), creates starter wordlists, and offers
an optional full security-tool install. If you pick user-local, add this to
`~/.bashrc` if it isn't already in your PATH:

```bash
export PATH="$HOME/.local/bin:$PATH"
```

Then run `openpen` from any terminal.

## Install on Termux (Android)

```bash
pkg update -y
pkg install -y git python3 curl
git clone https://github.com/xdguyissocoo/OpenPen.git
cd OpenPen
bash install.sh
openpen
```

## How to update

From inside OpenPen:

```bash
openpen update
```

This runs `git pull --ff-only` and refreshes permissions/launcher automatically.
Or manually:

```bash
cd OpenPen
git pull
bash install.sh --no-prompt
```

## Themes & look

Three color themes with gradient FIGlet-style logo and boxed menus:

```bash
openpen                          # default "cyber" theme
OPENPEN_THEME=matrix openpen     # green terminal theme
OPENPEN_THEME=crimson openpen    # red/amber theme
```

You can also switch themes inside the menu under **09 → 1)**. To make it
permanent, add `export OPENPEN_THEME=matrix` to `~/.bashrc`. `figlet` is used
automatically when installed; otherwise a built-in FIGlet-style ASCII logo is
rendered (large on wide screens, compact on narrow phones).

---

## Menu modules

| # | Module | What it does | Backend |
|---|--------|--------------|---------|
| 01 | **Wi-Fi Audit / Handshake Recovery** | Interface info, monitor mode, network scan, WPA handshake capture, handshake key recovery | `aircrack-ng` suite, `iw` |
| 02 | **Hash Identification & Cracking** | Detect hash type, hash strings/files, verify candidates, wordlist attack | `hashcat` → `john` → built-in pure-Python cracker (MD5, SHA-1/224/256/384/512, NTLM + mutations) |
| 03 | **Password / Service Login Audit** | Bounded wordlist login checks on services you own | `hydra`, or built-in rate-limited HTTP Basic / FTP checker |
| 04 | **Load / Resilience Testing** | Authorized HTTP & TCP resilience testing with strict caps | `wrk` → `ab` → built-in Python load generator |
| 05 | **Phishing Awareness Lab** | 10 generic themed training scenarios with a **live terminal capture feed** and optional local HTTPS | Python stdlib, **127.0.0.1 only** |
| 06 | **Network Recon & Vulnerability Scan** | Interface/ARP info, host discovery, port scan, `nmap --script safe`, DNS/WHOIS | `nmap`, `dig`, `whois`, or Python fallbacks |
| 07 | **Wordlist, Encoders & URL Inspector** | Candidate wordlist generator, Base64/URL/hash helpers, **URL masking / typosquat detector**, session log | Python stdlib |
| 08 | **Dependencies / Installer** | Check and optionally install external tools | `pkg` / `apt` / `dnf` / `pacman` / `zypper` |
| 09 | **Settings, Disclaimer & Logs** | Theme switcher, legal notice, session log, update | — |

### Phishing Awareness Lab (module 05)

Ten generic, clearly labelled category scenarios:

`gaming` (Roblox-like category), `code` (GitHub-like), `video` (YouTube-like),
`streaming` (Netflix-like), `music` (Spotify-like), `email` (webmail),
`social`, `corporate` (SSO/VPN), `wifi` (captive portal), `delivery`.

- Layouts are **generic category themes**, not clones of real websites: no real
  brand logos, trademarks, or copied login pages.
- Every page shows a bright red **"AUTHORIZED SECURITY AWARENESS SIMULATION —
  DO NOT ENTER REAL PASSWORDS"** banner.
- Demo submissions stream **live into your terminal** as formatted capture cards
  and are saved locally to `logs/phishing_capture.log` (mode `0600`). Nothing
  is forwarded off the device.
- Optional **local HTTPS** (`openssl` self-signed cert for `127.0.0.1`) to
  demonstrate certificate warnings.
- **No Cloudflare bypass, URL masking, or deceptive link cloaking** is included:
  those techniques exist to hide real credential-harvesting pages. Instead,
  module 05 → 3) (or module 07 → 3) provides a **defensive URL Masking
  Inspector** that flags `@` userinfo tricks, punycode/homographs, lookalike
  domains, shorteners, and brand spoofing.

### Command-line shortcuts

```bash
openpen --help          # usage
openpen --check         # show installed/missing tools & detected package manager
openpen --disclaimer    # print legal notice
openpen --banner        # print the logo only
openpen update          # git pull + refresh launcher
openpen wifi            # module 01
openpen hashes          # module 02
openpen passwords       # module 03
openpen stress          # module 04
openpen phishing        # module 05
openpen recon           # module 06
openpen utils           # module 07
openpen deps            # module 08
```

---

## Termux / Android notes for Wi-Fi auditing

Android's built-in Wi-Fi chipset usually **cannot** enter monitor mode or inject
packets. Reliable Wi-Fi capture requires a rooted device with **nexmon**-patched
firmware, or an external USB Wi-Fi adapter (OTG + powered hub), plus:

```bash
pkg install root-repo
pkg install aircrack-ng
```

On a Linux PC, `sudo apt install aircrack-ng iw` is usually enough.

---

## Built-in safety guardrails

- **Authorization gate:** every active module requires typing `I HAVE PERMISSION`;
  decisions are written to `logs/session.log` with UTC timestamps.
- **Private-by-default targets:** built-in scanners and load tests restrict
  targets to loopback/RFC1918/`.local` ranges; public targets require a second
  explicit confirmation.
- **Bounded load testing:** single source only, no IP spoofing, no amplification
  or reflection, capped duration/workers/request count and optional RPS limit.
- **Awareness simulation only:** binds strictly to `127.0.0.1`, labelled banner
  on every page, no real brand impersonation, no email, no credential forwarding.
- **Deauthentication** in the Wi-Fi module is opt-in, requires an additional
  confirmation, and is intended strictly for your own AP / lab.

---

## Project layout

```
OpenPen/
├── openpen              # main menu, themes & CLI dispatcher
├── install.sh           # Termux / Linux installer (apt, dnf, pacman, zypper)
├── lib/                 # bash modules (ui, banner, common, wifi, hashes, ...)
├── tools/               # dependency-free Python helpers
│   ├── hash_crack.py    # hash ID + wordlist recovery + pure-Python MD4/NTLM
│   ├── wordlist.py      # wordlist generator
│   ├── stress.py        # bounded HTTP/TCP load generator
│   ├── phishing_sim.py  # localhost awareness server + live terminal feed
│   ├── service_check.py # bounded HTTP Basic / FTP login checker
│   └── url_inspect.py   # defensive URL masking / typosquat inspector
├── wordlists/           # starter wordlists
├── logs/                # local session & simulation logs
├── LICENSE
└── README.md
```

## License

MIT License + Acceptable Use term — see [LICENSE](LICENSE). Use only with authorization.
