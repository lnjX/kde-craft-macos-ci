# KDE Craft macOS CI experiments

Reproduces KDE's macOS Craft CI jobs (sysadmin/craft-ci) on GitHub Actions, without
signing, to debug QXmpp test failures and check Kaidan's macOS bundles.

- `qxmpp.yml`: build QXmpp with Craft, run the tests like KDE CI and repeatedly with a
  watchdog that samples hanging tests.
- `kaidan.yml`: build and package Kaidan, start the app from the DMG offscreen and with the
  Cocoa platform plugin (screenshot), with the Craft root moved away.

Both workflows can open a tmate SSH session restricted to the actor's GitHub keys; the
connection string is posted on issue #1.
