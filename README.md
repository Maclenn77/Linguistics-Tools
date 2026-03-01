# Linguistics Tools Installer — README

A setup script for installing a full linguistics software environment on **Linux Mint** (or any Ubuntu 24.04-based distro). Designed for researchers, students, and instructors working in phonetics, corpus linguistics, and language documentation.

---

## Requirements

- **Linux Mint 21/22** (or Ubuntu 22.04 / 24.04)
- A user account with **sudo** privileges — do **not** run as root
- Internet connection (all tools are downloaded during installation)
- ~3 GB of free disk space
- At least **2 GB of RAM** (4 GB recommended for Voyant Tools)

---

## Quick Start

Open a terminal and run the following three commands:

```bash
# 1. Make the script executable
chmod +x install.sh

# 2. Run it
./install.sh
```

The script will walk you through each tool one by one. Some steps are automatic; a few require your input (see below).

---

## What Gets Installed

| # | Tool | Type | Purpose |
|---|------|------|---------|
| 1 | **Audacity** | Desktop app | Audio recording and editing |
| 2 | **Praat** | Desktop app | Phonetic analysis, spectrograms, scripting |
| 3 | **ELAN 7.0** | Desktop app | Multimodal linguistic annotation (MPI Nijmegen) |
| 4 | **Transcriber** | Desktop app | Legacy speech transcription (unmaintained since 2012) |
| 5 | **Phonetisaurus** | CLI tool | Grapheme-to-phoneme conversion |
| 6 | **HTK** | CLI toolkit | Hidden Markov Model speech toolkit (requires registration) |
| 7 | **WebMAUS CLI** | Python CLI | Forced alignment via BAS Munich remote service |
| 8 | **CLARIN WebLicht** | Desktop app | NLP tool chaining (tokenizer, POS tagger, parser) |
| 9 | **Voyant Tools** | Local server | Corpus text analysis, runs at `http://127.0.0.1:8888` |
| 10 | **R** | Language | Statistical computing (latest from CRAN) |
| 11 | **RStudio** | Desktop IDE | R development environment |
| — | **IPA fonts** | Fonts | SIL Doulos, SIL Charis, Linux Libertine, DejaVu Sans |
| — | **IBus IPA keyboard** | Input method | Type IPA symbols directly (requires post-install setup) |

---

## Steps That Require Your Input

### HTK (Step 6)
HTK is distributed by Cambridge University and requires a **free registration** before downloading. The script will pause and ask whether you have credentials.

- Register at: https://htk.eng.cam.ac.uk/register.shtml
- If you skip this step, you can re-run the HTK section later manually.

### Voyant Tools download (Step 9)
Voyant Server is approximately **200 MB**. The download may take a few minutes depending on your connection. The script will show a progress bar.

---

## Post-Install Steps

### IPA Keyboard Activation (requires reboot)

After the script finishes, reboot your computer, then follow these steps:

1. Go to **System Settings → Input Method** and set it to **IBus**
2. Open **IBus Preferences** (search for it in the app menu)
3. Go to **Input Method → Add → Other → IPA X-SAMPA**
4. Switch between your regular keyboard and the IPA layout with **Super + Space**

> **Tip:** For occasional IPA characters without switching layouts, enable a **Compose Key** under Keyboard → Layouts → Options → Position of Compose Key (Caps Lock or Right Alt work well).

> **Quick alternative with no setup:** [ipa.typeit.org](https://ipa.typeit.org) — click IPA symbols and copy-paste anywhere.

### R Linguistics Packages

After installing R and RStudio, open the R console and install the most useful linguistics packages:

```r
install.packages(c(
  "phonR",      # vowel plotting
  "vowels",     # vowel normalization
  "soundgen",   # sound synthesis and analysis
  "tuneR",      # audio file handling
  "seewave",    # acoustic analysis
  "stringr",    # string manipulation
  "quanteda",   # quantitative text analysis
  "ipa"         # IPA transcription utilities
))
```

---

## Launching Each Tool

| Tool | How to Launch |
|------|--------------|
| Audacity | App menu, or terminal: `audacity` |
| Praat | Terminal: `praat` |
| ELAN | Terminal: `java -jar /opt/ELAN/ELAN.jar`, or app menu |
| Transcriber | Terminal: `transcriber` |
| Phonetisaurus | Terminal: `phonetisaurus-g2pfst --help` |
| HTK | Terminal: `HCopy`, `HVite`, etc. |
| WebMAUS CLI | Terminal: `python3 -m bas_speechtools --help` |
| WebMAUS Web UI | App menu shortcut → opens browser |
| CLARIN WebLicht | Terminal: `java -jar /opt/WebLicht/WebLicht.jar`, or app menu |
| Voyant Tools | Terminal: `voyant` → opens `http://127.0.0.1:8888` |
| R | Terminal: `R` |
| RStudio | App menu, or terminal: `rstudio` |

---

## Notes on WebMAUS and CLARIN

**WebMAUS** is not a locally installed application — it is a **web service** hosted by the Bavarian Archive for Speech Signals (BAS) at LMU Munich. The script installs a Python CLI client that sends your files to the remote service for processing. You need an internet connection to use it.

> **Important:** ELAN has **built-in WebMAUS integration**. You do not need the CLI for basic workflows. In ELAN, go to:
> `Annotation → Recognize Annotations Using... → BAS Web Services`

WebMAUS web interface: https://clarin.phonetik.uni-muenchen.de/BASWebServices/interface

**CLARIN** is a research infrastructure, not a single application. The installable component here is **WebLicht**, which lets you chain NLP processing tools (tokenizers, POS taggers, dependency parsers) on your texts. The broader CLARIN ecosystem — including the Virtual Language Observatory — is accessible via the web:

- WebLicht wiki: https://weblicht.sfs.uni-tuebingen.de/weblichtwiki/
- CLARIN Virtual Language Observatory: https://vlo.clarin.eu

---

## Troubleshooting

**Script fails partway through**

Each tool is installed independently. If one step fails, you can re-run the script — already-installed tools will simply be skipped or updated. Look for the `[ERROR]` or `[WARN]` lines in the terminal output to identify which step failed.

**Praat has no sound**

Run these commands to install the required audio libraries:

```bash
sudo apt install libgtk-3-0 libasound2 libpulse0
```

**Voyant Tools won't start**

Voyant requires Java 11 specifically. Check which version is active:

```bash
java -version
```

If it shows a version other than 11, switch it:

```bash
sudo update-alternatives --config java
# Select the entry that says java-11
```

**ELAN won't launch**

Make sure Java is installed:

```bash
java -version
# If missing:
sudo apt install default-jre
```

**IBus IPA keyboard not appearing**

If the IPA keyboard doesn't show up after following the activation steps, try installing an alternative package:

```bash
sudo apt install ibus-table-others
```

Then repeat the IBus activation steps.

---

## Directory Layout After Installation

```
/usr/local/bin/praat          Praat binary
/usr/local/bin/voyant         Voyant Tools launcher wrapper
/opt/ELAN/                    ELAN installation
/opt/WebLicht/WebLicht.jar    CLARIN WebLicht
/opt/VoyantServer/            Voyant Tools server files
```

Desktop launchers for ELAN, WebLicht, Voyant Tools, and the WebMAUS web interface are added to your app menu automatically.

---

## Credits and Links

| Tool | Source |
|------|--------|
| Audacity | https://www.audacityteam.org |
| Praat | https://www.fon.hum.uva.nl/praat/ |
| ELAN | https://archive.mpi.nl/tla/elan |
| Transcriber | https://transag.sourceforge.net |
| Phonetisaurus | https://github.com/AdolfVonKleist/Phonetisaurus |
| HTK | https://htk.eng.cam.ac.uk |
| WebMAUS / BAS | https://clarin.phonetik.uni-muenchen.de/BASWebServices |
| CLARIN WebLicht | https://weblicht.sfs.uni-tuebingen.de |
| Voyant Tools | https://voyant-tools.org |
| R | https://www.r-project.org |
| RStudio | https://posit.co/download/rstudio-desktop/ |
| SIL Fonts | https://software.sil.org/fonts/ |
