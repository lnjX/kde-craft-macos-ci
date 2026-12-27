-- Local test server for the GUI tests, only reachable from the runner.
local base = "/root/gui"
data_path = base .. "/data"
pidfile = base .. "/prosody.pid"
log = { info = base .. "/log/prosody.log" }
interfaces = { "127.0.0.1" }
c2s_ports = { 5222 }
s2s_ports = {}
modules_disabled = { "s2s" }
run_as_root = true
modules_enabled = {
  "roster"; "saslauth"; "tls"; "disco"; "carbons"; "pep"; "private"; "blocklist"; "vcard4"; "vcard_legacy";
  "version"; "time"; "ping"; "mam"; "csi_simple"; "smacks"; "bookmarks"; "lastactivity"; "offline"; "register";
}
authentication = "internal_hashed"
c2s_require_encryption = true
allow_registration = true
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
  restrict_room_creation = false
Component "upload.xmpp.test" "http_file_share"
  http_file_share_size_limit = 50 * 1024 * 1024
  http_host = "xmpp.test"
  http_external_url = "https://xmpp.test:5281/"
