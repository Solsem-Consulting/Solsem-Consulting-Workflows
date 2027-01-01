# Exchange contract `solsem.exchange/v1` (CVSmia ↔ Karemo)

Two local desktop apps, CVSmia and Karemo, exchange files in a shared per-user folder. This document is the contract both follow. The owner
agreed it on 2026-11-30 and 2026-12-01. This copy in `Solsem-Consulting-Workflows` is the shared reference; the product repositories are asked to link here.

- Source: copied from cvsmia `docs/contracts/solsem-exchange-v1.md` and its samples at commit `ca3e2194eac6aa2814e3a2a615ed9890d1a1af4b`
  (2027-01-01). Only this introduction differs; the rules and samples are unchanged.
- Implementations: CVSmia and KaremoSuite each implement the contract in their own repository.
- Sample messages: [`solsem.exchange-v1/`](solsem.exchange-v1/). CVSmia's tests read its copy; Karemo is asked to copy them for its own
  tests. Change a rule and its samples together, here and in the product repositories.

## Folder

- Root: Windows `%LOCALAPPDATA%\Solsem Consulting\Exchange\`; macOS the App Group container
  `~/Library/Group Containers/<TEAM_ID>.no.solsemconsulting.exchange/` when the app is signed with that group, otherwise
  `~/Library/Application Support/Solsem Consulting/Exchange/`.
- Each app has `<root>/<app>/inbox/` and `<root>/<app>/processed/`, where `<app>` is `cvsmia` or `karemo`.
- macOS bundle ids: `no.solsemconsulting.cvsmia` and `no.solsemconsulting.karemo` (used with `open -b` to start the other app).

## Presence (v1.1)

- Each app makes its own inbox when it starts, and never makes the inbox of another app.
- An app counts as installed for this user when its inbox exists. A user may have only one of the apps; an app offers nothing for an app that is not
  there.
- A sender never makes the receiver's inbox. Without it, nothing is written and the user is told the other app is not on this computer.

## Files

- A message is one file, `<id>.json`, where `<id>` is the message id (UUID in `D` format, written in lowercase). A file whose name is not the id of its message
  is refused.
- The sender writes `<id>.json.tmp` in the receiver's inbox and then renames it, so a half-written file is never read. Receivers ignore `*.tmp`.
- Files over 1 MB (1,048,576 bytes) are not read.
- An app reads only its own inbox. It moves every file it has read (also a refused one) to its own `processed/`, so the user sees it once, and
  deletes files in `processed/` 30 days after they were handled: they hold personal data.
- Nothing is sent, attached or used without the user saying yes. Logs hold ids and error types only, never paths or content.

## Envelope

UTF-8 JSON without a byte order mark (BOM), camelCase names. A message is written without a BOM, and a file that starts with one is refused as
unreadable.

| Field | Type | Rule |
|---|---|---|
| `schema` | string | Exactly `solsem.exchange/v1`. Another value: refused (unsupported version). |
| `id` | UUID | Message id, equal to the file name. |
| `correlationId` | UUID | The workflow. An answer carries the `correlationId` of what it answers. Missing or empty: refused. |
| `type` | string | One of the types below. Unknown: refused. |
| `from` | string | `cvsmia` or `karemo`. Unknown: refused. |
| `createdAt` | string | ISO 8601 with the sender's offset, e.g. `2026-12-23T09:15:00+01:00`. |
| `payload` | object | Depends on `type`; `{}` when the type carries nothing. |

## Types

| Type | Direction | Payload |
|---|---|---|
| `posting.offer` | Karemo → CVSmia | `karemoPostingId` (string, required), `title` (string, required), `company` (string or null), `url` (string or null), `language` (string or null; Karemo sends null), `text` (string, required: the ad as plain text) |
| `posting.request` | CVSmia → Karemo | `{}`. Karemo lets the user pick a posting and answers with `posting.offer` in the same workflow, or `workflow.cancelled`. |
| `resume.tailored` | CVSmia → Karemo | `karemoPostingId` (as received in the offer), `resume` (a jsonresume object) |
| `workflow.cancelled` | either way | `{}`. The user stopped the workflow. |

A `posting.offer` without `karemoPostingId`, `title` or `text` is read as a message but is not a posting: the receiver tells the user once and moves
it away.

## Samples

| File | What it shows |
|---|---|
| `valid/posting.request.json` | CVSmia asks Karemo for a posting. |
| `valid/posting.offer.json` | Karemo's answer in the same workflow, as Karemo writes it (`language` null, text from the posting's fields). |
| `valid/resume.tailored.json` | CVSmia sends the tailored CV back for posting `42`. |
| `valid/workflow.cancelled.from-karemo.json`, `valid/workflow.cancelled.from-cvsmia.json` | Either app stops the workflow. |
| `invalid/unsupported-version.json` | `schema` is `solsem.exchange/v2`: refused. |
| `invalid/unknown-type.json`, `invalid/unknown-sender.json` | Unknown `type` or `from`: refused. |
| `invalid/missing-correlation-id.json` | No `correlationId`: refused. |
| `invalid/posting.offer.without-text.json` | A message, but not a posting. |

All valid samples share one `correlationId`, so together they are one workflow. The sample file names describe the case; to use one, copy it into
the receiver's inbox as `<id>.json` with the `id` inside it. All data in the samples is made up.

## Changing the contract

A change that an older app cannot read needs a new `schema` value (`solsem.exchange/v2`). Adding an optional payload field does not, as long as
receivers ignore fields they do not know. Agree a change in both repositories before either app ships it.
