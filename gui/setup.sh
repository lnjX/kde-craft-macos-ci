#!/bin/bash
# SPDX-FileCopyrightText: 2026 Linus Jahn <lnj@kaidan.im>
# SPDX-License-Identifier: CC0-1.0
#
# Sets up a local XMPP test environment for GUI tests on a macOS runner:
# Prosody for xmpp.test (with MUC and HTTP File Upload) using a test CA trusted by the system,
# accounts alice and bob (password test1234), a bot for bob, cliclick and a screenshot helper.
set -ex
G=$HOME/gui; mkdir -p $G/data $G/log $G/ca
cd $G
brew install -q prosody cliclick > /dev/null
python3 -m venv $G/venv && $G/venv/bin/pip install -q slixmpp aiohttp

# test CA + server certificate
openssl req -x509 -newkey rsa:2048 -nodes -days 30 -subj "/CN=Kaidan GUI Test CA" \
    -addext "basicConstraints=critical,CA:TRUE" -addext "keyUsage=critical,keyCertSign,cRLSign" \
    -keyout ca/ca.key -out ca/ca.crt
openssl req -newkey rsa:2048 -nodes -subj "/CN=xmpp.test" -keyout ca/xmpp.test.key -out ca/xmpp.test.csr
printf "subjectAltName=DNS:xmpp.test,DNS:*.xmpp.test\nextendedKeyUsage=serverAuth,clientAuth\nbasicConstraints=CA:FALSE\n" > ca/ext.cnf
openssl x509 -req -in ca/xmpp.test.csr -CA ca/ca.crt -CAkey ca/ca.key -CAcreateserial -days 30 -extfile ca/ext.cnf -out ca/xmpp.test.crt
cat ca/xmpp.test.crt ca/ca.crt > ca/xmpp.test.chain.crt
sudo security add-trusted-cert -d -r trustRoot -k /Library/Keychains/System.keychain ca/ca.crt
echo "127.0.0.1 xmpp.test conference.xmpp.test upload.xmpp.test" | sudo tee -a /etc/hosts

cat > prosody.cfg.lua <<CFG
local base = "$G"
data_path = base .. "/data"
pidfile = base .. "/prosody.pid"
log = { info = base .. "/log/prosody.log"; debug = base .. "/log/debug.log" }
interfaces = { "127.0.0.1" }
c2s_ports = { 5222 }
s2s_ports = {}
modules_disabled = { "s2s" }
modules_enabled = {
  "roster"; "saslauth"; "tls"; "disco"; "carbons"; "pep"; "private"; "blocklist"; "vcard4";
  "vcard_legacy"; "version"; "uptime"; "time"; "ping"; "mam"; "csi_simple"; "smacks";
  "bookmarks"; "lastactivity"; "offline"; "register";
}
authentication = "internal_hashed"
c2s_require_encryption = true
allow_registration = true
min_seconds_between_registrations = 0
archive_expires_after = "never"
default_archive_policy = true
ssl = { certificate = base .. "/ca/xmpp.test.chain.crt"; key = base .. "/ca/xmpp.test.key" }
http_interfaces = { "127.0.0.1" }
https_interfaces = { "127.0.0.1" }
http_ports = {}
https_ports = { 5281 }
https_ssl = { certificate = base .. "/ca/xmpp.test.chain.crt"; key = base .. "/ca/xmpp.test.key" }
http_external_url = "https://xmpp.test:5281/"
VirtualHost "xmpp.test"
Component "conference.xmpp.test" "muc"
  modules_enabled = { "muc_mam" }
Component "upload.xmpp.test" "http_file_share"
  http_file_share_size_limit = 50 * 1024 * 1024
  http_host = "xmpp.test"
  http_external_url = "https://xmpp.test:5281/"
CFG
prosody --config $G/prosody.cfg.lua -D
sleep 3
for u in alice bob; do prosodyctl --config $G/prosody.cfg.lua register $u xmpp.test test1234; done

# test files
mkdir -p ~/Documents/test-files
sips -s format jpeg -z 600 800 /System/Library/Desktop\ Pictures/*.heic --out ~/Documents/test-files/ 2>/dev/null | tail -1 || true
ls /System/Library/Desktop\ Pictures | head -3
echo "Hello from a text file" > ~/Documents/test-files/notes.txt
mkfile 3m ~/Documents/test-files/big.bin
ls -la ~/Documents/test-files

# bot for bob
nohup $G/venv/bin/python3 $GITHUB_WORKSPACE/gui/bot.py > $G/log/bot.log 2>&1 &
sleep 5; cat $G/log/bot.log

# screenshot branch
git -C $GITHUB_WORKSPACE worktree add --orphan -b shots-$GITHUB_RUN_ID $G/shots
