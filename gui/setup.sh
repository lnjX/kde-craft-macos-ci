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
brew install -q ejabberd cliclick > /dev/null
# virtual audio device, since runners have no microphone (voice messages, calls)
brew install -q --cask blackhole-2ch > /dev/null && sudo killall coreaudiod || echo "BlackHole not installed"
# the runner image disables the Notification Center UI, so no banners are shown
launchctl enable gui/$UID/com.apple.notificationcenterui.agent
launchctl bootstrap gui/$UID /System/Library/LaunchAgents/com.apple.notificationcenterui.plist || true
python3 -m venv $G/venv && $G/venv/bin/pip install -q slixmpp aiohttp

# test CA + server certificate
openssl req -x509 -newkey rsa:2048 -nodes -days 30 -subj "/CN=Kaidan GUI Test CA" \
    -addext "keyUsage=critical,keyCertSign,cRLSign" \
    -keyout ca/ca.key -out ca/ca.crt
openssl req -newkey rsa:2048 -nodes -subj "/CN=xmpp.test" -keyout ca/xmpp.test.key -out ca/xmpp.test.csr
printf "subjectAltName=DNS:xmpp.test,DNS:*.xmpp.test\nextendedKeyUsage=serverAuth,clientAuth\nbasicConstraints=CA:FALSE\nauthorityKeyIdentifier=keyid\nsubjectKeyIdentifier=hash\n" > ca/ext.cnf
openssl x509 -req -in ca/xmpp.test.csr -CA ca/ca.crt -CAkey ca/ca.key -CAcreateserial -days 30 -extfile ca/ext.cnf -out ca/xmpp.test.crt
cat ca/xmpp.test.crt ca/ca.crt > ca/xmpp.test.chain.crt
sudo security add-trusted-cert -d -r trustRoot -k /Library/Keychains/System.keychain ca/ca.crt
echo "127.0.0.1 xmpp.test conference.xmpp.test upload.xmpp.test" | sudo tee -a /etc/hosts

cat ca/xmpp.test.crt ca/xmpp.test.key ca/ca.crt > ca/server.pem
E=$(brew --prefix)/etc/ejabberd
cat > $E/ejabberd.yml <<CFG
hosts:
  - xmpp.test
loglevel: info
certfiles:
  - $G/ca/server.pem
listen:
  - port: 5222
    ip: "127.0.0.1"
    module: ejabberd_c2s
    max_stanza_size: 262144
    starttls_required: true
  - port: 5281
    ip: "127.0.0.1"
    module: ejabberd_http
    tls: true
    request_handlers:
      /upload: mod_http_upload
s2s_access: none
acl:
  local:
    user_regexp: ""
access_rules:
  local:
    allow: local
  c2s:
    allow: all
  muc_create:
    allow: local
  register:
    allow: all
modules:
  mod_adhoc: {}
  mod_avatar: {}
  mod_blocking: {}
  mod_bosh: {}
  mod_caps: {}
  mod_carboncopy: {}
  mod_client_state: {}
  mod_disco: {}
  mod_http_upload:
    host: upload.xmpp.test
    put_url: "https://xmpp.test:5281/upload"
    docroot: $G/upload
    max_size: 52428800
    custom_headers:
      "Access-Control-Allow-Origin": "*"
  mod_last: {}
  mod_mix:
    host: mix.xmpp.test
  mod_mix_pam: {}
  mod_register:
    ip_access: all
  mod_mam:
    db_type: mnesia
    assume_mam_usage: true
    default: always
  mod_muc:
    host: conference.xmpp.test
    access:
      - allow
    access_admin:
      - allow: local
    access_create: muc_create
    access_persistent: muc_create
    access_mam:
      - allow
    default_room_options:
      mam: true
  mod_offline:
    access_max_user_messages: max_user_offline_messages
  mod_ping: {}
  mod_privacy: {}
  mod_private: {}
  mod_pubsub:
    access_createnode: local
    plugins:
      - flat
      - pep
    force_node_config:
      storage:bookmarks:
        access_model: whitelist
  mod_push: {}
  mod_roster:
    versioning: true
  mod_sic: {}
  mod_stream_mgmt:
    resend_on_timeout: if_offline
  mod_vcard: {}
  mod_vcard_xupdate: {}
  mod_version: {}
CFG
mkdir -p $G/upload
ejabberdctl start
ejabberdctl started
for u in alice bob carol; do ejabberdctl register $u xmpp.test test1234; done

# test files
mkdir -p ~/Documents/test-files
sips -s format jpeg -z 600 800 /System/Library/Desktop\ Pictures/*.heic --out ~/Documents/test-files/ 2>/dev/null | tail -1 || true
ls /System/Library/Desktop\ Pictures | head -3
echo "Hello from a text file" > ~/Documents/test-files/notes.txt
mkfile 3m ~/Documents/test-files/big.bin
ls -la ~/Documents/test-files

# bot for bob
sleep 1; nohup $G/venv/bin/python3 $GITHUB_WORKSPACE/gui/bot.py > $G/log/bot.log 2>&1 &
sleep 5; cat $G/log/bot.log

# screenshot branch
git -C $GITHUB_WORKSPACE worktree add --orphan -b shots-$GITHUB_RUN_ID $G/shots
