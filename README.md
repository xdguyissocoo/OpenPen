```
  ____   _____   ______  _   _   _____   ______  _   _
 / __ \ |  __ \ |  ____|| \ | | |  __ \ |  ____|| \ | |
| |  | || |__) || |__  |  \| | | |__) || |__  |  \| |
| |  | ||  ___/ |  __| | |\  | |  ___/ |  __| | |\  |
| |__| || |     | |____|_| \_|| |     | |____|_| \_|
 \____/ |_|     |______|      |_|     |______|      |
```

# OpenPen

**An open-source terminal penetration-testing toolkit for Termux & Linux.**

> ## ⚠️ USE WITH YOUR OWN DEVICE ONLY — OR ONLY IF YOU HAVE EXPLICIT WRITTEN PERMISSION
>
> OpenPen is built for lawful education, CTFs, your own hardware/lab, and
> authorized security assessments. Every active module requires you to type
> `I HAVE PERMISSION`, and the confirmation is logged with a UTC timestamp.
> Unauthorized scanning, deauthentication, password testing, load testing or
> social-engineering simulation can break laws and ISP terms. You are solely
> responsible for how you use this tool.

---

## Install on Termux (via `git clone`)

```bash
pkg update -y
pkg install -y git python3 curl
git clone https://github.com/xdguyissocoo/OpenPen.git
cd OpenPen
bash install.sh
```

Then launch from anywhere:

```bash
openpen
```

`install.sh` installs core packages, makes scripts executable, creates starter
wordlists, and links `openpen` into `$PREFIX/bin`.

### Install on Debian / Ubuntu Linux

```bash
sudo apt install -y git python3 curl
git clone https://github.com/xdguyissocoo/OpenPen.git
cd OpenPen
bash install.sh
sudo ln -sf "$(pwd)/openpen" /usr/local/bin/openpen
openpen
```

### Update / Uninstall

```bash
cd OpenPen && git pull           # update
rm -f "$PREFIX/bin/openpen" && rm -rf OpenPen   # uninstall (Termux)
```

---

## Menu modules

| # | Module | What it does | Backend |
|---|--------|--------------|---------|
| 01 | **Wi-Fi Audit / Handshake Recovery** | Interface info, monitor mode, network scan, WPA handshake capture, handshake key recovery | `aircrack-ng` suite (`airodump-ng`, `aireplay-ng`, `aircrack-ng`), `iw` |
| 02 | **Hash Identification & Cracking** | Detect hash type, hash strings/files, verify candidates, wordlist attack | `hashcat` → `john` → built-in pure-Python cracker (MD5, SHA-1/224/256/384/512, NTLM + common mutations) |
| 03 | **Password / Service Login Audit** | Bounded wordlist login checks on services you own | `hydra`, or built-in rate-limited HTTP Basic / FTP checker |
| 04 | **Load / Stress Testing** | Authorized HTTP & TCP resilience testing with strict caps | `wrk` → `ab` → built-in Python load generator |
| 05 | **Phishing Awareness Simulation** | Clearly labelled local training page + awareness takeaway | Python stdlib, **127.0.0.1 only** |
| 06 | **Network Recon & Vulnerability Scan** | Interface/ARP info, host discovery, port scan, `nmap --script safe`, DNS/WHOIS | `nmap`, `dig`, `whois`, or Python fallbacks |
| 07 | **Wordlist & Encoding Utilities** | Candidate wordlist generator, Base64/URL/hash helpers, local MAC generator, session log | Python stdlib |
| 08 | **Dependencies / Installer** | Check and optionally install external tools | `pkg` / `apt` |
| 09 | **Disclaimer & Session Log** | Legal notice and local activity log | — |

Everything works **without root or extra packages** for the built-in Python
modules; external tools are optional upgrades detected automatically.

### Command-line shortcuts

```bash
openpen --help          # usage
openpen --check         # show installed/missing tools
openpen --disclaimer    # print legal notice
openpen wifi            # jump to module 01
openpen hashes          # jump to module 02
openpen passwords       # jump to module 03
openpen stress          # jump to module 04
openpen phishing        # jump to module 05
openpen recon           # jump to module 06
openpen utils           # jump to module 07
openpen deps            # jump to module 08
```

---

## Termux / Android notes for Wi-Fi auditing

Android's built-in Wi-Fi chipset usually **cannot** enter monitor mode or inject
packets. Reliable Wi-Fi capture requires:

- a rooted device with **nexmon**-patched firmware, **or**
- an external USB Wi-Fi adapter supporting monitor mode (OTG + powered hub), plus
- Termux root repository packages:

```bash
pkg install root-repo
pkg install aircrack-ng
```

On plain Linux, `sudo apt install aircrack-ng iw` is usually sufficient.

---

## Built-in safety guardrails

- **Authorization gate:** every active module requires typing `I HAVE PERMISSION`;
  decisions are written to `logs/session.log` with UTC timestamps.
- **Private-by-default targets:** built-in scanners and load tests restrict
  targets to loopback/RFC1918/`.local` ranges; public targets require a second
  explicit confirmation.
- **Bounded load testing:** single source only, no IP spoofing, no amplification
  or reflection, capped duration/workers/request count and optional RPS limit.
- **Awareness simulation only:** the phishing module binds strictly to
  `127.0.0.1`, displays a loud training banner on every page, never impersonates
  real brands, never sends email, and never forwards captured demo input off the
  device. Captures go to `logs/phishing_capture.log` (mode `0600`).
- **Deauthentication** in the Wi-Fi module is opt-in, requires additional
  confirmation, and is intended strictly for your own access point / lab.

---

## Project layout

```
OpenPen/
├── openpen              # main menu & CLI dispatcher
├── install.sh           # Termux / Linux installer
├── lib/                 # bash modules (banner, common, wifi, hashes, ...)
├── tools/               # dependency-free Python helpers
│   ├── hash_crack.py    # hash ID + wordlist recovery + pure-Python MD4/NTLM
│   ├── wordlist.py      # wordlist generator
│   ├── stress.py        # bounded HTTP/TCP load generator
│   ├── phishing_sim.py  # localhost awareness-training server
│   └── service_check.py # bounded HTTP Basic / FTP login checker
├── wordlists/           # starter wordlists (created by install.sh)
├── logs/                # local session & simulation logs
├── LICENSE
└── README.md
```

## License

MIT License — see [LICENSE](LICENSE). Use only with authorization.
