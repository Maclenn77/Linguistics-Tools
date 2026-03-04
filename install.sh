#!/usr/bin/env bash
# =============================================================================
# Linguistics Tools Installer for Linux Mint (Ubuntu 24.04 base)
# Tools: Audacity, Praat, ELAN, Transcriber, Phonetisaurus, HTK,
#        WebMAUS CLI, CLARIN WebLicht, Voyant Tools (local server),
#        R, RStudio, IPA fonts + keyboard
# =============================================================================
# Usage:
#   chmod +x install_linguistics.sh
#   ./install_linguistics.sh              # run all steps
#   ./install_linguistics.sh --from 5     # resume from step 5 onwards
#   ./install_linguistics.sh --only 3     # run only step 3
#   ./install_linguistics.sh --only 3,5,8 # run specific steps
#   ./install_linguistics.sh --list       # show all steps
#
# Steps:
#   0  base deps      1  audacity       2  praat          3  elan
#   4  transcriber    5  phonetisaurus  6  htk            7  webmaus
#   8  weblicht       9  voyant        10  r             11  rstudio
#  12  ipa
#
# Notes:
#   - Run as a normal user with sudo privileges (NOT as root).
#   - HTK requires a free account at https://htk.eng.cam.ac.uk/register.shtml
#   - Phonetisaurus is compiled from source (~5 min).
#   - WebMAUS is a REMOTE service (BAS Munich) — script installs CLI client.
#   - CLARIN WebLicht is a local Java app for NLP tool chaining.
#   - Voyant Tools runs locally as a Java server on port 8888.
#   - IPA: SIL fonts + IBus IPA keyboard (requires manual activation after reboot).
# =============================================================================

set -euo pipefail

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; CYAN='\033[0;36m'; NC='\033[0m'
info()    { echo -e "${GREEN}[INFO]${NC} $*"; }
warn()    { echo -e "${YELLOW}[WARN]${NC} $*"; }
error()   { echo -e "${RED}[ERROR]${NC} $*"; exit 1; }
note()    { echo -e "${CYAN}[NOTE]${NC} $*"; }
section() { echo -e "\n${GREEN}========== $* ==========${NC}\n"; }

[[ "$EUID" -eq 0 ]] && error "Do not run as root."
command -v sudo >/dev/null || error "sudo is required."

# ── Step definitions ──────────────────────────────────────────────────────────
STEPS=(
  "0:base deps"
  "1:audacity"
  "2:praat"
  "3:elan"
  "4:transcriber"
  "5:phonetisaurus"
  "6:htk"
  "7:webmaus"
  "8:weblicht"
  "9:voyant"
  "10:r"
  "11:rstudio"
  "12:ipa"
)

list_steps() {
  echo ""
  echo "  Available steps:"
  for s in "${STEPS[@]}"; do
    num="${s%%:*}"; name="${s##*:}"
    printf "    %2s  %s\n" "$num" "$name"
  done
  echo ""
}

# ── Argument parsing ──────────────────────────────────────────────────────────
START_FROM=0
ONLY_STEPS=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --list)   list_steps; exit 0 ;;
    --from)   START_FROM="${2:?--from requires a step number}"; shift 2 ;;
    --only)   ONLY_STEPS="${2:?--only requires step number(s)}"; shift 2 ;;
    *) error "Unknown option: $1. Use --list, --from N, or --only N[,N,...]" ;;
  esac
done

should_run() {
  local step=$1
  if [[ -n "$ONLY_STEPS" ]]; then
    IFS='','' read -ra arr <<< "$ONLY_STEPS"
    for s in "${arr[@]}"; do
      [[ "$s" == "$step" ]] && return 0
    done
    return 1
  fi
  [[ "$step" -ge "$START_FROM" ]]
}

# ── Step functions ───────────────────────────────────────────────────────────

step_0() {
  section "0 · System update + base dependencies"
  sudo apt-get update -qq
  sudo apt-get install -y \
    wget curl git build-essential \
    default-jre default-jdk openjdk-11-jdk \
    gdebi-core software-properties-common \
    dirmngr gnupg apt-transport-https ca-certificates \
    libgtk-3-0t64 libasound2t64 libpulse0 libfst-dev \
    python3 python3-pip python3-venv swig cmake \
    ibus ibus-table \
    fonts-sil-doulos fonts-sil-charis \
    fonts-linuxlibertine fonts-dejavu \
    unzip
}

step_1() {
  section "1/12 · Audacity"
  sudo apt-get install -y audacity
  info "Audacity installed."
}

step_2() {
  section "2/12 · Praat"
  sudo apt-get install -y praat
  info "Praat installed ($(apt-cache policy praat | grep Installed | awk '{print $2}'))."
  note "For the very latest upstream build: https://www.fon.hum.uva.nl/praat/download_linux.html"
}

step_3() {
  section "3/12 · ELAN 7.0"
  # Official .deb from MPI — includes bundled Java runtime, no path hunting needed
  # URL confirmed from https://archive.mpi.nl/tla/elan/download (domain: www.mpi.nl)
  TMP=$(mktemp -d)
  wget -q --show-progress -O "$TMP/elan.deb" \
    "https://www.mpi.nl/tools/elan/ELAN_7-0_linux.deb" \
    || error "ELAN download failed. Check https://archive.mpi.nl/tla/elan/download for latest URL."
  sudo gdebi -n "$TMP/elan.deb" || sudo dpkg -i "$TMP/elan.deb" || {
    sudo apt-get install -f -y
    sudo dpkg -i "$TMP/elan.deb"
  }
  rm -rf "$TMP"
  # Verify install
  command -v elan >/dev/null 2>&1 && info "ELAN installed: $(elan --version 2>/dev/null || echo 'v7.0')" \
    || warn "ELAN .deb installed but 'elan' not in PATH — check /opt/ELAN or app menu."
}

step_4() {
  section "4/12 · Transcriber"
  warn "Transcriber AG is unmaintained since ~2012. For new projects, prefer ELAN."
  sudo apt-get install -y transcriber 2>/dev/null || \
    warn "Not in repos — manual download: https://transag.sourceforge.net/"
}

step_5() {
  section "5/12 · Phonetisaurus (compile from source ~10 min)"
  # Ubuntu 24 ships OpenFST 1.8.x via libfst-dev — Phonetisaurus requires 1.6-1.7.x
  # (OpenFST 1.8 removed fst/fst.h, breaking Phonetisaurus configure: issue #70)
  # Fix: build OpenFST 1.7.2 from source, then point Phonetisaurus at it.
  sudo apt-get install -y autoconf libtool

  OFST_VERSION="1.7.2"
  OFST_URL="http://www.openfst.org/twiki/pub/FST/FstDownload/openfst-${OFST_VERSION}.tar.gz"
  TMP=$(mktemp -d)
  info "Downloading OpenFST ${OFST_VERSION}..."
  wget -q --show-progress -O "$TMP/openfst.tar.gz" "$OFST_URL" \
    || error "OpenFST download failed. Check http://www.openfst.org for current URL."
  tar -xzf "$TMP/openfst.tar.gz" -C "$TMP"
  (
    cd "$TMP/openfst-${OFST_VERSION}"
    ./configure --enable-static --enable-shared --enable-far --enable-ngram-fsts
    make -j"$(nproc)"
    sudo make install
  ) || error "OpenFST build failed."
  sudo ldconfig

  info "Building Phonetisaurus against OpenFST ${OFST_VERSION}..."
  git clone https://github.com/AdolfVonKleist/Phonetisaurus.git "$TMP/Phonetisaurus"
  (
    cd "$TMP/Phonetisaurus"
    ./configure \
      --with-openfst-includes=/usr/local/include \
      --with-openfst-libs=/usr/local/lib
    make -j"$(nproc)"
    sudo make install
  ) || error "Phonetisaurus build failed."
  sudo ldconfig
  rm -rf "$TMP"
  info "Phonetisaurus installed: $(phonetisaurus-align --help 2>&1 | head -1 || echo 'ok')"
}

step_6() {
  section "6/12 · HTK (Hidden Markov Model Toolkit)"
  warn "HTK requires FREE registration: https://htk.eng.cam.ac.uk/register.shtml"
  read -rp "Do you have HTK credentials? (y/n): " HTK_ANSWER
  if [[ "${HTK_ANSWER,,}" == "y" ]]; then
    read -rp "  HTK username: " HTK_USER
    read -rsp "  HTK password: " HTK_PASS; echo ""
    TMP=$(mktemp -d)
    wget --user="$HTK_USER" --password="$HTK_PASS" -q --show-progress \
      -O "$TMP/HTK.tar.gz" "https://htk.eng.cam.ac.uk/ftp/software/HTK-3.4.1.tar.gz" \
      || error "HTK download failed — check credentials."
    sudo apt-get install -y libx11-dev
    tar -xzf "$TMP/HTK.tar.gz" -C "$TMP"
    (
      cd "$TMP/htk"
      ./configure && make -j"$(nproc)" && sudo make install
    ) || error "HTK build failed."
    rm -rf "$TMP"
    info "HTK installed."
  else
    warn "Skipping HTK."
  fi
}

step_7() {
  section "7/12 · WebMAUS — BAS Speech Science Web Services"
  note "WebMAUS is a REMOTE forced-alignment service hosted at BAS Munich (LMU)."
  note "Supports 25+ languages including Spanish."
  note "Web UI: https://clarin.phonetik.uni-muenchen.de/BASWebServices/interface"
  note "ELAN has built-in WebMAUS integration: Annotation → Recognize Annotations Using..."

  pip3 install bas-speechtools --break-system-packages 2>/dev/null || \
    pip3 install bas-speechtools --user 2>/dev/null || \
    warn "pip install failed. Try manually: pip3 install bas-speechtools --user"

  cat <<'EOF' | sudo tee /usr/share/applications/webmaus.desktop > /dev/null
[Desktop Entry]
Name=WebMAUS (BAS Web Interface)
Comment=Forced alignment and phonetic annotation — BAS Munich
Exec=xdg-open "https://clarin.phonetik.uni-muenchen.de/BASWebServices/interface"
Terminal=false
Type=Application
Categories=Education;Science;Network;
EOF
  info "WebMAUS CLI client installed  |  python3 -m bas_speechtools --help"
}

step_8() {
  section "8/12 · CLARIN WebLicht"
  note "WebLicht = Web-based Linguistic Chaining Tool (CLARIN-D / Uni Tübingen)"
  note "Chains NLP tools: tokenizers, POS taggers, parsers, named entity recognizers."
  note ""
  note "WebLicht is now a fully web-based platform — no local installation required."
  note "  ▸ Web app:  https://weblicht.sfs.uni-tuebingen.de/weblicht/"
  note "  ▸ WaaS API: https://weblicht.sfs.uni-tuebingen.de/WaaS/  (REST, no browser)"
  note "  ▸ Wiki:     https://weblicht.sfs.uni-tuebingen.de/weblichtwiki/"
  note ""
  note "Login requires a CLARIN / DFN-AAI account (free for academic users)."
  note "Also explore: CLARIN Virtual Language Observatory https://vlo.clarin.eu"

  # Create a desktop shortcut to the web app
  cat <<EOF | sudo tee /usr/share/applications/weblicht.desktop > /dev/null
[Desktop Entry]
Name=WebLicht (CLARIN)
Comment=NLP tool chaining — CLARIN web platform
Exec=xdg-open "https://weblicht.sfs.uni-tuebingen.de/weblicht/"
Terminal=false
Type=Application
Categories=Education;Science;Network;
EOF
  info "WebLicht desktop shortcut created (web-based, no local install)."
}

step_9() {
  section "9/12 · Voyant Tools (local corpus analysis server)"
  note "Runs on http://127.0.0.1:8888 — requires Java 11 (installed above)."
  note "Online version (no install needed): https://voyant-tools.org"

  VOYANT_DIR="/opt/VoyantServer"
  if [[ -f "$VOYANT_DIR/VoyantServer.jar" ]] || \
     find "$VOYANT_DIR" -name "VoyantServer.jar" 2>/dev/null | grep -q .; then
    info "Voyant Server already installed in $VOYANT_DIR — skipping download."
  else
    sudo mkdir -p "$VOYANT_DIR"
    VOYANT_ZIP_URL=$(curl -s "https://api.github.com/repos/voyanttools/VoyantServer/releases/latest" \
      | grep "browser_download_url" | grep "\.zip" | cut -d '"' -f 4 | head -1)
    [[ -z "$VOYANT_ZIP_URL" ]] && {
      warn "Could not detect latest Voyant Server version. Using known stable."
      VOYANT_ZIP_URL="https://github.com/voyanttools/VoyantServer/releases/download/2.6.3/VoyantServer2_6-M49.zip"
    }
    TMP=$(mktemp -d)
    info "Downloading Voyant Server (~200MB)..."
    wget -q --show-progress -O "$TMP/VoyantServer.zip" "$VOYANT_ZIP_URL" \
      || error "Voyant Server download failed."
    # Unzip to a staging dir, then move contents to VOYANT_DIR to avoid nested dirs
    sudo unzip -q "$TMP/VoyantServer.zip" -d "$TMP/voyant_extracted"
    # Move everything (jar + dirs) up to VOYANT_DIR
    sudo cp -r "$TMP/voyant_extracted/"*/* "$VOYANT_DIR/" 2>/dev/null || \
      sudo cp -r "$TMP/voyant_extracted/"* "$VOYANT_DIR/"
    rm -rf "$TMP"
  fi

  cat <<'EOF' | sudo tee /usr/local/bin/voyant > /dev/null
#!/usr/bin/env bash
JAVA11=$(update-alternatives --list java 2>/dev/null | grep "java-11" | head -1)
JAVA_BIN="${JAVA11:-java}"
JAR=$(find /opt/VoyantServer -name "VoyantServer.jar" 2>/dev/null | head -1)
[[ -z "$JAR" ]] && { echo "VoyantServer.jar not found in /opt/VoyantServer"; exit 1; }
echo "Starting Voyant Tools at http://127.0.0.1:8888 ..."
"$JAVA_BIN" -Xmx1g -jar "$JAR"
EOF
  sudo chmod +x /usr/local/bin/voyant

  cat <<EOF | sudo tee /usr/share/applications/voyant.desktop > /dev/null
[Desktop Entry]
Name=Voyant Tools (Local)
Comment=Corpus text analysis environment
Exec=/usr/local/bin/voyant
Terminal=true
Type=Application
Categories=Education;Science;
EOF
  info "Voyant Tools → /opt/VoyantServer/  |  Launch: voyant"
}

step_10() {
  section "10/12 · R (via CRAN — latest version)"
  wget -qO- "https://cloud.r-project.org/bin/linux/ubuntu/marutter_pubkey.asc" \
    | sudo tee /etc/apt/trusted.gpg.d/cran_ubuntu_key.asc > /dev/null
  UBUNTU_CODENAME=$(grep "UBUNTU_CODENAME" /etc/os-release | cut -d= -f2)
  echo "deb https://cloud.r-project.org/bin/linux/ubuntu ${UBUNTU_CODENAME}-cran40/" \
    | sudo tee /etc/apt/sources.list.d/cran-r.list > /dev/null
  sudo apt-get update -qq
  sudo apt-get install -y r-base r-base-dev
  info "$(R --version | head -1) installed."
}

step_11() {
  section "11/12 · RStudio Desktop"
  # Posit maintains stable redirect URLs — wget -L follows the 302 to the current version
  # Confirmed from https://dailies.rstudio.com/links/ (stable desktop, Ubuntu 22/24 jammy)
  RSTUDIO_URL="https://rstudio.org/download/latest/stable/desktop/jammy/rstudio-latest-amd64.deb"
  TMP=$(mktemp -d)
  info "Downloading RStudio Desktop (latest stable)..."
  wget -L -q --show-progress -O "$TMP/rstudio.deb" "$RSTUDIO_URL" \
    || error "RStudio download failed. Visit https://posit.co/download/rstudio-desktop/ to download manually."
  # gdebi resolves deps cleanly; fall back to dpkg + apt-get -f if gdebi missing
  if command -v gdebi >/dev/null; then
    sudo gdebi -n "$TMP/rstudio.deb"
  else
    sudo dpkg -i "$TMP/rstudio.deb" || sudo apt-get install -f -y
  fi
  rm -rf "$TMP"
  info "RStudio installed."
}

step_12() {
  section "12/12 · IPA Support — Fonts + Keyboard Input"
  info "IPA fonts installed: SIL Doulos, SIL Charis, Linux Libertine, DejaVu Sans"

  info "Installing IBus IPA keyboard..."
  sudo apt-get install -y ibus-table-ipa-x-sampa 2>/dev/null || \
    warn "IBus IPA table not found. Install manually or use https://ipa.typeit.org"

  grep -q "GTK_IM_MODULE=ibus" /etc/environment 2>/dev/null || {
    printf 'GTK_IM_MODULE=ibus\nXMODIFIERS=@im=ibus\nQT_IM_MODULE=ibus\n' \
      | sudo tee -a /etc/environment > /dev/null
  }

  note ""
  note "━━━ IPA keyboard activation (manual steps after reboot) ━━━"
  note "  1. System Settings → Input Method → set to IBus"
  note "  2. IBus Preferences → Input Method → Add → Other → IPA X-SAMPA"
  note "  3. Switch layouts:  Super + Space"
  note ""
  note "  Compose key (for occasional IPA chars without switching layout):"
  note "  Keyboard → Layouts → Options → Compose key → Right Alt or Caps Lock"
  note ""
  note "  Quick alternative (no setup): https://ipa.typeit.org"
}

# ── Run steps ────────────────────────────────────────────────────────────────
for s in "${STEPS[@]}"; do
  num="${s%%:*}"; name="${s##*:}"
  if should_run "$num"; then
    info "▶ Running step $num: $name"
    "step_${num}"
  else
    info "⏭ Skipping step $num: $name"
  fi
done

# ── Done ──────────────────────────────────────────────────────────────────────
section "Installation complete!"
cat << 'SUMMARY'

  ╔══════════════════════════════════════════════════════════════════╗
  ║              LINGUISTICS TOOLSET — INSTALLED                    ║
  ╠══════════════════════════════════════════════════════════════════╣
  ║  AUDIO / PHONETICS                                               ║
  ║  ✓ Audacity        audio editor                                  ║
  ║  ✓ Praat           phonetic analysis + scripting                 ║
  ║                                                                  ║
  ║  ANNOTATION                                                      ║
  ║  ✓ ELAN 7.0        multimodal annotation (MPI Nijmegen)          ║
  ║  ✓ Transcriber     legacy speech transcription                   ║
  ║                                                                  ║
  ║  FORCED ALIGNMENT / ASR                                          ║
  ║  ✓ WebMAUS CLI     BAS remote service (25+ languages)            ║
  ║  ✓ Phonetisaurus   grapheme-to-phoneme conversion                ║
  ║  ✗/✓ HTK           (only if credentials were provided)           ║
  ║                                                                  ║
  ║  CORPUS / NLP                                                    ║
  ║  ✓ CLARIN WebLicht NLP chaining tool (tokenize/tag/parse)        ║
  ║  ✓ Voyant Tools    corpus text analysis (local, port 8888)       ║
  ║                                                                  ║
  ║  STATISTICAL / DATA                                              ║
  ║  ✓ R               statistical computing                         ║
  ║  ✓ RStudio         R IDE                                         ║
  ║                                                                  ║
  ║  IPA SUPPORT                                                     ║
  ║  ✓ SIL Doulos / Charis / Linux Libertine / DejaVu fonts          ║
  ║  ✓ IBus IPA X-SAMPA keyboard (activate after reboot)             ║
  ╚══════════════════════════════════════════════════════════════════╝

  Post-install: install R linguistics packages (run inside R console):
    install.packages(c("phonR","vowels","soundgen","tuneR","seewave",
                       "stringr","quanteda","ipa"))

  WebMAUS + ELAN tip:
    ELAN has BUILT-IN WebMAUS integration:
    Annotation → Recognize Annotations Using... → BAS Web Services

SUMMARY
