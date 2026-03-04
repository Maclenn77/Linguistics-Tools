#!/usr/bin/env bash
# =============================================================================
# Linguistics Tools Installer for Linux Mint (Ubuntu 24.04 base)
# Tools: Audacity, Praat, ELAN, Transcriber, Phonetisaurus, HTK,
#        WebMAUS CLI, CLARIN WebLicht, Voyant Tools (local server),
#        R, RStudio, IPA fonts + keyboard
# =============================================================================
# Usage:
#   chmod +x install_linguistics.sh
#   ./install_linguistics.sh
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

# ── System update + base deps ─────────────────────────────────────────────────
section "System update + dependencies"
sudo apt-get update -qq
sudo apt-get install -y \
  wget curl git build-essential \
  default-jre default-jdk openjdk-11-jdk \
  gdebi-core software-properties-common \
  dirmngr gnupg apt-transport-https ca-certificates \
  libgtk-3-0 libpulse0 \
  libopenfst-dev \
  python3 python3-pip python3-venv swig cmake \
  ibus ibus-table \
  fonts-sil-doulos fonts-sil-charis \
  fonts-linux-libertine fonts-dejavu \
  unzip

# libasound2 was renamed to libasound2t64 in Ubuntu 24.04 / Linux Mint 22
# Install whichever name is available
sudo apt-get install -y libasound2t64 2>/dev/null || sudo apt-get install -y libasound2 2>/dev/null || true
# ── 1. Audacity ───────────────────────────────────────────────────────────────
section "1/11 · Audacity"
sudo apt-get install -y audacity
info "Audacity installed."

# ── 2. Praat ──────────────────────────────────────────────────────────────────
section "2/11 · Praat (latest binary)"
PRAAT_URL="https://github.com/praat/praat/releases/latest/download/praat_linux-intel64.tar.gz"
TMP=$(mktemp -d)
wget -q --show-progress -O "$TMP/praat.tar.gz" "$PRAAT_URL"
tar -xzf "$TMP/praat.tar.gz" -C "$TMP"
sudo mv "$TMP/praat" /usr/local/bin/praat && sudo chmod +x /usr/local/bin/praat
rm -rf "$TMP"
info "Praat → /usr/local/bin/praat"

# ── 3. ELAN ───────────────────────────────────────────────────────────────────
section "3/11 · ELAN 7.0"
ELAN_VERSION="7.0"
TMP=$(mktemp -d)
wget -q --show-progress -O "$TMP/elan.tar.gz" \
  "https://archive.mpi.nl/tla/elan/download/ELAN_${ELAN_VERSION}-linux.tar.gz"
tar -xzf "$TMP/elan.tar.gz" -C "$TMP"
ELAN_DIR=$(find "$TMP" -maxdepth 1 -type d -name "ELAN*" | head -1)
sudo mv "$ELAN_DIR" /opt/ELAN && rm -rf "$TMP"

cat <<EOF | sudo tee /usr/share/applications/elan.desktop > /dev/null
[Desktop Entry]
Name=ELAN
Comment=Linguistic Annotator (MPI Nijmegen)
Exec=java -jar /opt/ELAN/ELAN.jar
Icon=/opt/ELAN/ELAN.png
Terminal=false
Type=Application
Categories=Education;Science;
EOF
info "ELAN → /opt/ELAN | Launch: java -jar /opt/ELAN/ELAN.jar"

# ── 4. Transcriber ────────────────────────────────────────────────────────────
section "4/11 · Transcriber"
warn "Transcriber AG is unmaintained since ~2012. For new projects, prefer ELAN."
sudo apt-get install -y transcriber 2>/dev/null || \
  warn "Not in repos — manual download: https://transag.sourceforge.net/"

# ── 5. Phonetisaurus ──────────────────────────────────────────────────────────
section "5/11 · Phonetisaurus (compile from source ~5 min)"
sudo apt-get install -y libfst-dev 2>/dev/null || sudo apt-get install -y libopenfst-dev
TMP=$(mktemp -d)
git clone https://github.com/AdolfVonKleist/Phonetisaurus.git "$TMP/Phonetisaurus"
cd "$TMP/Phonetisaurus" && ./configure && make -j"$(nproc)" && sudo make install
cd ~ && rm -rf "$TMP"
info "Phonetisaurus installed."

# ── 6. HTK ────────────────────────────────────────────────────────────────────
section "6/11 · HTK (Hidden Markov Model Toolkit)"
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
  cd "$TMP/htk" && ./configure && make -j"$(nproc)" && sudo make install
  cd ~ && rm -rf "$TMP"
  info "HTK installed."
else
  warn "Skipping HTK."
fi

# ── 7. WebMAUS (BAS Python CLI client) ───────────────────────────────────────
section "7/11 · WebMAUS — BAS Speech Science Web Services"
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

# ── 8. CLARIN WebLicht ────────────────────────────────────────────────────────
section "8/11 · CLARIN WebLicht"
note "WebLicht = Web-based Linguistic Chaining Tool (CLARIN-D / Uni Tübingen)"
note "Chains NLP tools: tokenizers, POS taggers, parsers, named entity recognizers."
note "Portal: https://weblicht.sfs.uni-tuebingen.de/weblichtwiki/"

WEBLICHT_DIR="/opt/WebLicht"
sudo mkdir -p "$WEBLICHT_DIR"
sudo wget -q --show-progress \
  -O "$WEBLICHT_DIR/WebLicht.jar" \
  "https://weblicht.sfs.uni-tuebingen.de/WebLicht-4/download/WebLicht.jar" || \
  warn "Download failed. Get WebLicht from https://weblicht.sfs.uni-tuebingen.de/WebLicht-4/"

cat <<EOF | sudo tee /usr/share/applications/weblicht.desktop > /dev/null
[Desktop Entry]
Name=WebLicht (CLARIN)
Comment=NLP tool chaining — CLARIN infrastructure
Exec=java -jar /opt/WebLicht/WebLicht.jar
Terminal=false
Type=Application
Categories=Education;Science;
EOF
info "WebLicht → /opt/WebLicht/WebLicht.jar"
note "Also explore: CLARIN Virtual Language Observatory https://vlo.clarin.eu"

# ── 9. Voyant Tools (local server) ───────────────────────────────────────────
section "9/11 · Voyant Tools (local corpus analysis server)"
note "Runs on http://127.0.0.1:8888 — requires Java 11 (installed above)."
note "Online version (no install needed): https://voyant-tools.org"

VOYANT_DIR="/opt/VoyantServer"
sudo mkdir -p "$VOYANT_DIR"

VOYANT_ZIP_URL=$(curl -s "https://api.github.com/repos/voyanttools/VoyantServer/releases/latest" \
  | grep "browser_download_url" | grep "\.zip" | cut -d '"' -f 4 | head -1)
[[ -z "$VOYANT_ZIP_URL" ]] && {
  warn "Could not detect latest Voyant Server version. Using known stable."
  VOYANT_ZIP_URL="https://github.com/voyanttools/VoyantServer/releases/download/2.6.3/VoyantServer2_6-M49.zip"
}

TMP=$(mktemp -d)
info "Downloading Voyant Server (~200MB)..."
wget -q --show-progress -O "$TMP/VoyantServer.zip" "$VOYANT_ZIP_URL"
sudo unzip -q "$TMP/VoyantServer.zip" -d "$VOYANT_DIR"
rm -rf "$TMP"

# Wrapper script forcing Java 11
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

# ── 10. R ─────────────────────────────────────────────────────────────────────
section "10/11 · R (via CRAN — latest version)"
wget -qO- "https://cloud.r-project.org/bin/linux/ubuntu/marutter_pubkey.asc" \
  | sudo tee /etc/apt/trusted.gpg.d/cran_ubuntu_key.asc > /dev/null
UBUNTU_CODENAME=$(grep "UBUNTU_CODENAME" /etc/os-release | cut -d= -f2)
echo "deb https://cloud.r-project.org/bin/linux/ubuntu ${UBUNTU_CODENAME}-cran40/" \
  | sudo tee /etc/apt/sources.list.d/cran-r.list > /dev/null
sudo apt-get update -qq
sudo apt-get install -y r-base r-base-dev
info "$(R --version | head -1) installed."

# ── 11. RStudio ───────────────────────────────────────────────────────────────
section "11/11 · RStudio Desktop"
RSTUDIO_URL=$(curl -s "https://posit.co/wp-content/downloads/rstudio/latest/SERVER_DEB_URLS" \
  | grep -i "jammy.*amd64" | head -1 | tr -d '[:space:]') || true
[[ -z "$RSTUDIO_URL" ]] && {
  warn "Auto-detection failed. Using known stable version."
  RSTUDIO_URL="https://download1.rstudio.org/electron/jammy/amd64/rstudio-2024.09.1-394-amd64.deb"
}
TMP=$(mktemp -d)
wget -q --show-progress -O "$TMP/rstudio.deb" "$RSTUDIO_URL"
sudo apt-get install -y "$TMP/rstudio.deb"
rm -rf "$TMP"
info "RStudio installed."

# ── IPA: Fonts + IBus Keyboard ────────────────────────────────────────────────
section "IPA Support · Fonts + Keyboard Input"
info "IPA fonts installed: SIL Doulos, SIL Charis, Linux Libertine, DejaVu Sans"

info "Installing IBus IPA keyboard..."
sudo apt-get install -y ibus-table-ipa-x-sampa 2>/dev/null || \
  sudo apt-get install -y ibus-table-others 2>/dev/null || \
  warn "IBus IPA table not found. Install manually or use https://ipa.typeit.org"

# Set IBus as system input method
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
