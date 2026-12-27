# SPDX-FileCopyrightText: 2026 Linus Jahn <lnj@kaidan.im>
# SPDX-License-Identifier: CC0-1.0
#
# Bot for bob@xmpp.test: accepts subscriptions, answers messages, logs everything.
# Commands: "file" sends a file via HTTP File Upload, "img" an image, "echo <text>".
# Received file URLs are downloaded and their size is logged.
import os
os.environ["SSL_CERT_FILE"] = os.path.expanduser("~/gui/ca/ca.crt")
import asyncio, glob, logging, ssl
import aiohttp
from slixmpp import ClientXMPP

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(message)s")
CA = os.path.expanduser("~/gui/ca/ca.crt")


class Bot(ClientXMPP):
    def __init__(self):
        super().__init__("bob@xmpp.test/bot", "test1234")
        self.ca_certs = CA
        for p in ["xep_0030", "xep_0066", "xep_0084", "xep_0153", "xep_0199", "xep_0280", "xep_0363", "xep_0045", "xep_0447"]:
            try:
                self.register_plugin(p)
            except Exception as e:
                logging.info("plugin %s: %s", p, e)
        self.auto_authorize = True
        self.auto_subscribe = True
        self.add_event_handler("session_start", self.start)
        self.add_event_handler("message", self.message)

    async def start(self, _):
        self.send_presence()
        await self.get_roster()
        logging.info("bot online")

    async def upload(self, path):
        url = await self["xep_0363"].upload_file(path, domain="upload.xmpp.test")
        return url

    async def message(self, msg):
        if msg["type"] not in ("chat", "normal") or not msg["body"]:
            return
        body = msg["body"]
        logging.info("RECV from %s: %r (xml: %s)", msg["from"], body, str(msg)[:2000])
        reply = msg.reply()
        if body == "file":
            url = await self.upload(os.path.expanduser("~/Documents/test-files/notes.txt"))
        elif body == "img":
            url = await self.upload(sorted(glob.glob(os.path.expanduser("~/Documents/test-files/*.jpg")))[0])
        else:
            url = None
        if url:
            reply = self.make_message(msg["from"].bare, url, mtype="chat")
            reply["oob"]["url"] = url
            reply.send()
            logging.info("SENT file %s", url)
            return
        for u in [w for w in body.split() if w.startswith("https://")]:
            async with aiohttp.ClientSession() as s:
                async with s.get(u, ssl=ssl.create_default_context(cafile=CA)) as r:
                    data = await r.read()
                    logging.info("DOWNLOADED %s: %d bytes, status %d", u, len(data), r.status)
        if body.startswith("echo "):
            self.send_message(msg["from"].bare, "bot: " + body[5:], mtype="chat")
        elif not body.startswith("https://"):
            self.send_message(msg["from"].bare, "bot received: " + body, mtype="chat")


bot = Bot()
bot.connect(("127.0.0.1", 5222))
asyncio.get_event_loop().run_forever()
