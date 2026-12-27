#!/bin/bash
# SPDX-FileCopyrightText: 2026 Linus Jahn <lnj@kaidan.im>
# SPDX-License-Identifier: CC0-1.0
#
# Runs in WSL: server.sh setup <repo dir>   creates CA, certificate and accounts
#              server.sh run                runs Prosody and the bot in the foreground
set -e
G=/root/gui
if [ "$1" = setup ]; then
    repo=$2
    mkdir -p $G/{data,log,ca} && cd $G
    openssl req -x509 -newkey rsa:2048 -nodes -days 30 -subj "/CN=Kaidan GUI Test CA" \
        -addext "keyUsage=critical,keyCertSign,cRLSign" -keyout ca/ca.key -out ca/ca.crt
    openssl req -newkey rsa:2048 -nodes -subj "/CN=xmpp.test" -keyout ca/xmpp.test.key -out ca/xmpp.test.csr
    printf "subjectAltName=DNS:xmpp.test,DNS:*.xmpp.test\nextendedKeyUsage=serverAuth,clientAuth\nbasicConstraints=CA:FALSE\nauthorityKeyIdentifier=keyid\nsubjectKeyIdentifier=hash\n" > ca/ext.cnf
    openssl x509 -req -in ca/xmpp.test.csr -CA ca/ca.crt -CAkey ca/ca.key -CAcreateserial -days 30 -extfile ca/ext.cnf -out ca/xmpp.test.crt
    cat ca/xmpp.test.crt ca/ca.crt > ca/xmpp.test.chain.crt
    tr -d '\r' < "$repo/windows/prosody.cfg.lua" > prosody.cfg.lua
    tr -d '\r' < "$repo/gui/bot.py" > bot.py
    luac5.4 -p prosody.cfg.lua 2> /dev/null || true
    grep -q xmpp.test /etc/hosts || echo "127.0.0.1 xmpp.test conference.xmpp.test upload.xmpp.test" >> /etc/hosts
    for u in alice bob carol; do prosodyctl --root --config $G/prosody.cfg.lua register $u xmpp.test test1234; done
    mkdir -p ~/Documents/test-files
    echo "Hello from a text file" > ~/Documents/test-files/notes.txt
    cp "$repo"/work-img/*.jpg ~/Documents/test-files/ 2> /dev/null || true
    exit 0
fi
cd $G
prosody --root --config $G/prosody.cfg.lua -F > log/prosody.out 2>&1 &
sleep 4
python3 bot.py > log/bot.log 2>&1 &
wait
