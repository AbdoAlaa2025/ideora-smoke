# IDEORA smoke test

Public repo for smoke-testing the **published** IDEORA APK on a real Android emulator.
No source code here: the workflow downloads the published APK (release asset `smoke`) and runs it.

Smoke = install → launch → wait for `mCurrentFocus` to be our package → create/open a note with text
(via the real ACTION_SEND path) → back → assert the app is still in the foreground → screenshots as artifacts.
