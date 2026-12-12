# Lumen privacy policy

Lumen is a personal AI chat app for Android, built for one person and published
so that it can be installed and updated from this repository. This policy
describes what the app actually does with data.

Last updated: 12 December 2026.

## What stays on your phone

- Your conversations, saved messages, drafts, workspace files, attachments and
  settings are stored in the app's private storage on the device. They are not
  uploaded anywhere by Lumen.
- There is no Lumen account server, no analytics, no crash reporting and no
  advertising SDK in the app.
- App lock (PIN and biometrics) is checked on the device.

## What leaves your phone, and when

When you send a message, the app sends that message, the recent turns of the
conversation it needs for context, and any file you attached to the AI provider
you selected in the app (for example a model served through ChatBox or Free.ai).
That provider processes the request under its own terms and privacy policy.
Lumen does not keep a copy on any server, because Lumen has no server.

If you link a Google account, and a model asks to read or act on your mail, the
relevant message content is included in that request to the same provider you
selected. It is used to answer you, and it is not used by Lumen to train
anything, not sold, and not shared with anyone else.

If you link a GitHub account, the repository names, file contents and actions a
model needs are sent to GitHub to perform the action you asked for, and the
result is sent to your AI provider so it can answer you.

## Google access

Lumen asks only for Gmail permissions needed to read, search, label, archive,
compose and send mail on your behalf, and only acts when you ask it to in a
chat. It cannot change your password and does not read mail in the background.
Google OAuth tokens are stored in the Android keystore on your device. You can
unlink at any time in Settings, which deletes the stored tokens.

## GitHub access

Lumen uses a GitHub token you provide, or a device-flow login, to list
repositories, read and write files, create commits and branches and open pull
requests on your account, only when you ask it to in a chat. The token is stored
in the Android keystore on your device. Unlinking deletes it.

## What Lumen never does

- It does not sell or rent your data.
- It does not use your mail, repositories or chats to train models.
- It does not send your data to any party other than the AI provider serving the
  request you made, Google (for the Gmail actions you asked for) and GitHub (for
  the repository actions you asked for).
- It does not collect analytics or device identifiers for tracking.

## Deleting your data

Unlinking an account removes its tokens from the device keystore. Deleting a
chat removes it from the device. Uninstalling the app removes all local data,
including chats, settings and tokens. Because Lumen keeps no server-side copy,
there is nothing left to delete anywhere else.

## Contact

Questions about this policy: vghhhhhhhhh65@gmail.com
