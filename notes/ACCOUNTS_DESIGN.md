# Optional accounts, share links and talking in groups: design

Status: proposal, December 2026. Nothing here is built yet. Read with
notes/WEB_NOTES.md (what exists) and WEB_HANDOFF (the promises).

## The promise, restated

The site and the app stay free, with no ads and no trackers, and **everything
that works today keeps working without signing in**. An account is only for
talking with other people: seeing who is in a group, writing to them, sharing
prayer requests, keeping your share links in one place. Nothing that is about
your own reading is ever behind a sign-in.

Notes stay readable only on your devices. Signing in never gives the server
your notes, highlights or prayer journal.

## 1. Sign-in methods

| Method | Cost | From a phone | Notes |
| --- | --- | --- | --- |
| Passkey (fingerprint, face or screen lock) | Free | Nothing to set up | Web: WebAuthn in every current browser. Android app: Credential Manager, which needs `/.well-known/assetlinks.json` on branded4life.net naming the app and its signing key (the Worker can serve it). No passwords to store or leak. |
| Email code (6 digits, also a link) | Free at this size with a sending service | Make an account at the service, add its DNS records in Cloudflare, paste one API key into GitHub secrets | Needed for people without passkeys and to get back in after losing a phone. |
| Google sign-in | Free | Google Cloud console works in a phone browser (desktop site) | Optional, later. Adds Google to the privacy page. |
| Apple sign-in | 99 US dollars a year (Apple Developer Program) | Possible | Skip: there is no iPhone app, and passkeys already cover Apple devices. |
| Passwords | Free | - | Not offered: they get reused, leaked and forgotten. |

**Recommendation:** passkeys plus email code. Google later only if people ask.

Email sending options (check the current terms when signing up; these
change):
- **Resend**: free plan of about 3,000 emails a month, 100 a day, one domain.
  Simple HTTP API from the Worker. Recommended to start.
- **Cloudflare Email Service** (sending from Workers): keeps everything in one
  account; check whether it needs the Workers Paid plan (5 US dollars a month)
  before choosing it.
- The IONOS mailbox stays as it is for the owner's own mail; it is not used for
  sending codes.

Mail is sent from `no-reply@branded4life.net`. The existing MX and TXT records
for IONOS stay; the service adds its own SPF/DKIM records alongside.

## 2. What runs where (all on the current Cloudflare account)

- **D1** (new, free plan: 5 GB, about 5 million rows read and 100,000 written a
  day): accounts, sign-in keys, sessions, groups, members, messages, reports,
  share link index. Far above what this needs.
- **R2** (existing bucket `branded-4-life-files`): the content of share links
  (`shares/<id>.json`), group plans (as now), encrypted sync copies (as now).
- **Worker** (existing): new routes under `/StudyBible/api/account/*`,
  `/StudyBible/api/groups/*`, `/StudyBible/api/shares/*`, and the share pages
  `/s/<id>`. Free plan: 100,000 requests a day.
- Server library for passkeys: SimpleWebAuthn (runs in Workers). Rate limits:
  Workers rate limiting binding, plus per-account counters in D1.

## 3. What an account holds

- id (random), display name (2 to 40 characters, required, can be changed),
  avatar as a colour and an initial (no photo uploads; see moderation)
- sign-in: passkeys (public keys only) and/or one email address, used only for
  codes and account notices, never newsletters
- created date, last sign-in date, a 13+ age confirmation tick
- friends (both sides must accept), people blocked
- groups joined, and role in each (owner, helper, member)
- share links made while signed in
- group plans owned (made while signed in, or claimed from this device)
- **linked sync**: see section 4. The server never holds the sync code.

Not held: notes, highlights, bookmarks, prayer journal, sermon notes, reading
history, location, contacts, device ids, analytics.

Sessions: a random token, stored hashed in D1. Website: an `HttpOnly; Secure;
SameSite=Lax` cookie on branded4life.net, only set after signing in (the only
cookie on the site). App: the token in Android's encrypted storage, sent as
`Authorization: Bearer`. Sessions last 180 days and are listed under "Signed-in
devices" with a Sign out button each.

## 4. Accounts and encrypted sync

Sync stays as it is: a 25-character code made on the device, everything locked
on the device, the server keeps a locked copy it cannot read. An account adds
convenience without breaking that:

- **With a passkey** that supports the PRF extension (Chrome and Android,
  Safari 18 and later): the device asks the passkey for a secret, uses it to
  lock the sync code, and the server keeps only that locked code. Signing in
  on a new device with the same passkey unlocks it there, so sync starts
  without typing the code. The server cannot unlock it.
- **Otherwise** (email sign-in, older browsers): the account shows "Sync is on
  for this account. Type your sync code on this device once." Nothing about
  the code is on the server.
- Turning sync off, or deleting the account, deletes the locked code.

Group messages and prayer requests (section 5) are **not** end-to-end
encrypted in this design, so that group owners and the site owner can act on
reports. The privacy page says so plainly, and the prayer journal stays
private and never goes to a group unless the reader shares one entry.

## 5. Share links on branded4life.net (replaces gecko-study codes)

Owner's rule (2026-12-12): everything shared is an official
`https://branded4life.net/s/<id>` link whose content is stored on the server.
No text codes, no `gecko-study:` links in anything new.

- `POST /StudyBible/api/shares` with `{kind, title, body}`; kinds: `study`
  (reading list or notes), `plan`, `verse`, `pack` (study packs),
  `sermon`, `friend` (reading with a friend invite). The Worker checks the
  shape and size (same limits as share.ts today), stores it in R2
  `shares/<id>.json`, and answers `{id, url, editKey}`.
- Locked shares (reading with a friend, PR 37): the room code is also the key
  that locks every message, so it never goes to the server. A `friend` share
  stores only the place, and the code rides after the `#`:
  `/s/<id>#CODE`. Any future share whose content is locked follows the same
  rule: the key stays in the fragment.
- id: 10 random characters (a to z, 0 to 9), so links cannot be guessed.
- **No sign-in needed to share.** Signed out, the device keeps the `editKey`
  to change or delete the share later. Signed in, the share is also listed
  under the account ("Your shared links") and can be deleted from any device.
- `/s/<id>` is a real page: the Worker puts the title and a preview card in it
  (as `worker/seo.ts` does for chapters), then the app opens it: Open, Save to
  my lists, Follow this plan. The Android app opens these links directly (app
  links via the same assetlinks.json); otherwise the page offers the app.
- Group plan links (`/StudyBible/group/<id>`) are already branded4life.net
  links and stay as they are; new ones may also be given a `/s/` short form.
- **Old codes keep opening.** `gecko-study:` text, `#gecko-study:` links and
  share files are still read (share.ts and study_share.dart stay as readers),
  but the share sheets no longer make them. Opening an old code offers "Make
  a branded4life.net link for this".
- Shares never expire on their own; the person who made them can delete them;
  reported shares can be removed (section 7).

**For the sibling threads building reading with a friend, shareable studies
and study packs:** create content through `/api/shares` and hand out
`/s/<id>` links; do not add new text codes. The share API needs no account,
so it can be built first (PR A below) and those features switch to it as
soon as it lands. Anything that today takes a no-account random token (group
ticks, friend invites) keeps working signed out; an account only adds a name.

## 6. What an account lets people do together

All inside small, invite-only groups. There is no public directory, no public
profile, no search for people.

1. **Groups**: a group has a name, an owner, helpers, members and an invite
   link (`/s/<id>` of kind `group`, can be turned off and remade). Members can
   leave at any time. Up to 200 members to start.
2. **Group plan progress with names**: the existing group plans show counts
   only; inside a group, members who are signed in can choose "Show my name on
   this plan's progress" (off by default). Signed-out readers still tick
   anonymously and count.
3. **Reading with a friend**: the no-account version (an invite link) stays.
   Signed in, a friend can be invited by name from the friends list, and you
   see each other's place in the shared plan.
4. **Shared studies in a group**: post a share link into the group; members
   open it or save it.
5. **Talking in a group**: short text messages (up to 1,000 characters), one
   conversation per group and one thread per plan day ("Day 12: Romans 8"),
   replies one level deep, "Amen" and "Praying" reactions. No pictures, files
   or links to other sites at first (links to branded4life.net are fine).
6. **Prayer requests to a group**: a request with an optional "anonymous to
   members" switch (the group owner still sees who wrote it), "I prayed"
   counts, "Answered" marking by the writer, and requests that close after 30
   days unless renewed. A journal entry is only shared when the reader taps
   Share to group on it.
7. Notifications: a count on the Groups page when there is something new.
   No email notifications at first, and no push (no push server yet).

## 7. Moderation and abuse controls

- Signing in is needed to write anything others see in a group; reading a
  share link is not.
- Text only; length limits; links to other sites removed or shown as plain
  text; rate limits (for example 30 messages an hour, 10 groups made a day, 20
  share links an hour per device or account, 5 email codes an hour per
  address).
- Every message, request, share and member can be reported, with a reason.
  Something reported by 3 different people is hidden until reviewed.
- Group owners and helpers: remove a message, remove or ban a member, turn
  the invite link off and remake it, close the group.
- Anyone: block a person (their messages are hidden for you, and they cannot
  invite you or ask to be friends), leave any group.
- Site owner: an Admin page at `/StudyBible/admin`, only for accounts listed
  in a Worker secret, with the report queue, remove content, suspend an
  account, and a log of actions. Usable on a phone.
- Age: 13 and over to sign in (a tick on sign-up); the privacy page says so.
- Urgent help: messages and prayer requests that mention self-harm show the
  existing urgent help card to the writer (on the device; nothing is
  reported automatically).
- A plain community rules page (`/StudyBible/rules`) linked from sign-up and
  every report button.

## 8. Privacy, export and deletion

- **Export**: Yours > Account > Download my account, a JSON file with the
  profile, groups, messages and requests you wrote, share links you made.
  (Your notes are already in the normal backup.)
- **Delete account**: takes effect at once: profile, email, passkeys,
  sessions, friends, locked sync code and share links you made are deleted;
  your messages become "Deleted member" with the text removed; groups you own
  pass to a helper or close. Backups of D1 (Time Travel) age out within 30 days,
  and the privacy page says so.
- Inactive accounts: after 2 years without a sign-in, a notice by email, then
  deletion 30 days later.
- Nothing about an account is sent to any other company except the email
  sending service (the address and the code) and, if added, Google at sign-in.

**Privacy page changes**: a new "If you make an account" section: what is kept
(section 3), who can see what (group members see your name and what you write
in that group; nobody else), the one cookie, the email service named, how
long things are kept, export and delete, the age rule, and that group messages
are not end-to-end encrypted but notes and sync are. The "no accounts" lines
change to "no account needed". **Credits**: add the passkey library and the
email service.

**What needs a network** (for the notice in the app and on the site, and the
Play Store listing): reading, study, plans, prayer, notes and everything else
work offline (after the offline pack on the website). These need a
connection: making or opening a share link for the first time, group plans,
groups and messages, prayer requests to a group, signing in, sync, radio,
recorded voices, and downloads. A small "Needs a connection" line goes on
each of those, and the Yours page's offline section lists them. A share
opened once is kept on the device and opens offline after that.

## 9. One account for the site and the Android app

- Same API, same database, same sign-in methods. The app talks to
  `https://branded4life.net/StudyBible/api/...`.
- Passkeys made on the site work in the app (and the other way) once
  assetlinks.json is live; email codes are typed into the app, so no deep link
  is needed for sign-in.
- Share links open in the app when it is installed (app links), and the app
  makes `/s/` links instead of gecko-study codes.
- The app's Mine screen gets an Account row beside Sync; the Groups page sits
  under Explore (Together room) on both.

## 10. Order of work (small stacked PRs)

Each PR keeps everything working signed out, has tests, and updates
WEB_NOTES.md.

- **A. Share links** (no account needed; built in PR 42, branch share-links:
  `shares/<id>.json` holds `owner: null` for later claiming, the edit key's
  SHA-256 is in R2 metadata `edit`, `/s/<id>` goes on to `/StudyBible/shared/<id>`): R2 `shares/`, `/api/shares`, `/s/<id>`
  pages with previews, share sheets on the site make links, old codes still
  open; the "needs a connection" notice on the site. Unblocks the sibling
  threads.
- **B. App share links**: the Android app makes and opens `/s/` links
  (app links + assetlinks.json); same notice in the app.
- **C. Accounts core**: D1 database (created by the Website workflow like the
  R2 bucket), migrations, passkey sign-up and sign-in, sessions, display name,
  signed-in devices, export, delete; privacy page and credits update.
- **D. Email code sign-in** (needs the email service key).
- **E. Groups**: create, invite, join, leave, roles; names on group plan
  progress; claim existing group plans made on this device.
- **F. Talking in groups**: messages, day threads, prayer requests,
  reactions, sharing studies into a group; reports, blocks, rate limits, the
  rules page.
- **G. Admin page** for the site owner.
- **H. Linked sync** (passkey PRF) and friends / reading with a friend by name.
- **I. Android app accounts**: sign in, groups, messages, requests (the same
  API).
- **J. Optional**: Google sign-in, email notices of new messages.

## 11. Things the owner does from a phone

1. Nothing for PR A and B. For B, the app's signing SHA-256 must be in
   assetlinks.json: it can be read from the signing key in CI (notes/SIGNING.md).
2. For C: nothing; the workflow creates the D1 database with the existing
   Cloudflare token (it may need the token's D1 edit permission added: Cloudflare
   dashboard > API tokens > edit > add "D1: Edit").
3. For D: sign up at the email service, add the domain, tap its "add DNS
   records" (or copy the 3 or 4 records into Cloudflare DNS), make an API key,
   add it on GitHub as the secret `EMAIL_API_KEY`.
4. For G: add your own account id as the Worker secret `ADMIN_IDS` (a GitHub
   secret, passed by the workflow).
5. Optional Google sign-in: a Google Cloud project and OAuth client, about 10
   minutes in the desktop site view.

Costs at today's size: 0 dollars a month. The first likely cost is the email
service if sign-ins pass about 100 a day, or Workers Paid (5 US dollars a
month) if the Cloudflare email service needs it.
