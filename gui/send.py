# SPDX-FileCopyrightText: 2026 Linus Jahn <lnj@kaidan.im>
# SPDX-License-Identifier: CC0-1.0
#
# Sends messages as bob@xmpp.test/sender: send.py <to> <text>...
import os, sys, asyncio
os.environ["SSL_CERT_FILE"] = os.path.expanduser("~/gui/ca/ca.crt")
from slixmpp import ClientXMPP
to, texts = sys.argv[1], sys.argv[2:]
c = ClientXMPP("bob@xmpp.test/sender", "test1234")
c.ca_certs = os.path.expanduser("~/gui/ca/ca.crt")
async def start(_):
    c.send_presence()
    for t in texts:
        c.send_message(to, t, mtype="chat")
        await asyncio.sleep(2)
    await asyncio.sleep(1)
    c.disconnect()
c.add_event_handler("session_start", start)
c.add_event_handler("disconnected", lambda _: asyncio.get_event_loop().stop())
c.connect(("127.0.0.1", 5222))
asyncio.get_event_loop().run_forever()
