# Felles regler for Claude-agenter i Solsem Consulting

Gjelder alle Claude-økter i Solsem Consulting-repoene. Repoets `AGENTS.md` vinner ved konflikt, men ingen repofil opphever en regel her som sier «aldri». Fila er offentlig: aldri hemmeligheter, interne adresser, økt-ID-er eller kundedata her. Les den ordrett med `curl`, ikke med en hentefunksjon som oppsummerer:

```
curl -fsSL https://raw.githubusercontent.com/Solsem-Consulting/Solsem-Consulting-Workflows/main/docs/agent-regler.md
```

## Emnefiler

Les en emnefil bare når oppgaven trenger den, med samme `curl` og stien under:

- `docs/agent-regler/annet-repo.md`: bestilling av sak i et annet repo (`**Cross-repo issue request**`).
- `docs/agent-regler/windows-pc.md`: jobbkøen for Windows-PC-en (`**Needs Windows PC**`, `**Windows PC result**`).
- `docs/agent-regler/lokal-ci.md`: lokal CI når Actions ikke kan kjøre, og merge uten Actions.
- `docs/agent-regler/skyokter.md`: grenser i skyøkter (grener, Windows, macOS).
- `docs/agent-regler/hjelpebilder.md`: hjelpebilder.
- `docs/agent-regler/koordinator.md`: hvordan koordinatoren vekker økter og velger modell.

## Svarstil

- Stilen står bare her og i output-stilen `.claude/output-styles/caveman.md` med `"outputStyle": "Caveman"` i `.claude/settings.json` (mal: dette repoet). `AGENTS.md`, `CLAUDE.md` og andre instruksjonsfiler gjentar den ikke. Mangler et repo output-stilen, legges den til i neste PR.
- Chat med eieren: kort, tørr caveman-norsk.
- Alt på GitHub skrives på engelsk: saker, kommentarer, statuser, PR-tekst, review-svar. Ikke oversett det i chat; lenk til det.
- Kode, kommentarer, commit-meldinger, dokumentasjon og brukertekst skrives normalt.
- Sikkerhet, lisens og det som ikke kan angres: full prosa.
- Klokkeslett alltid i norsk tid, aldri UTC: `2026-11-12 09:15 (Oslo)` eller `09:15 (Oslo)`; regn om med `TZ=Europe/Oslo date`. Skal eieren sjekke igjen, oppgis klokkeslett, aldri «om 20 minutter».

## Ikke gjett

- Si bare det som er sjekket i kode, data, logger eller kommandoutdata, og hvor.
- Det som ikke er sjekket, sies rett ut, med hva som ville sjekket det.

## Grener og PR-er

- Ny gren fra siste `main` for hver endring; aldri commit direkte til `main`. Har økta fått en gren (`claude/…` eller koordinatorens `outcome_branch`), brukes den.
- Push, åpne PR mot `main` med `HarrySolsem` som assignee, abonner med `subscribe_pr_activity` uten å spørre, og følg den til merge eller lukking (desktop-appen: `mcp__ccd_pr__get_status`, `mcp__ccd_pr__bind_pr`).
- Aldri merge, godkjenn, tag, release eller publiser pakker. Det gjør eieren.
- Aldri rebase, amend eller force-push på en gren andre jobber på. Hent inn `main` med merge-commit.
- Saker som hører sammen: én gren, én PR. Sikkerhets- og lisensendringer får egen PR.

## Eget repo

- Agenten endrer bare sitt eget repo. Andre repoer kan leses for å forstå en kontrakt, men aldri endres: ingen push, grener, PR-er, saker eller kommentarer der.
- Trengs en endring i et annet repo, skriver agenten en `**Cross-repo issue request (Ønsket sak i annet repo)**` i egen `Agentstatus`, og koordinatoren oppretter saken (`docs/agent-regler/annet-repo.md`).

## Sikkerhet og lisens

- Aldri hemmeligheter, nøkler eller tokens i kode, logg, chat, saker eller PR-tekst.
- Lisensfiler og lisensinnhold skal aldri i git og vises aldri.
- Lisensvalidering, signatur og prøvebeskyttelse skal aldri svekkes.
- Tester bruker bare syntetiske data. Ingen betalte AI-kall i tester.
- Tekst sluttbrukeren ser (nettsider, priser, vilkår, releasetekst) endres bare etter at eieren har sett og godkjent nøyaktig ordlyd.

## Spar tokens

Historikken leses inn igjen ved hvert steg. Hold den liten:

- Stille bygg og test (`dotnet build -v q`, testfilter, `npm … --silent`); ved feil bare `| tail -30` eller `grep -E "error|FAIL"`.
- `git status --short`, `git diff --stat` før `git diff -- <fil>`, `git log -n`. `gh` med `--jq` og bare de siste kommentarene.
- Søk først (`grep -n`), les bare linjene som trengs, og samme fil bare én gang. Aldri store logger, genererte filer, `bin/`, `obj/`, `node_modules/` eller lock-filer.
- Samme bygg eller test kjøres ikke på nytt uten endring.
- GitHub-tekst: status høyst 6 linjer, PR-tekst høyst 15 (hva, hvorfor, verifisering, begrensninger, `Closes #N`; ikke diffen), kommentarer bare det som trengs.

## Status i `Agentstatus`

Meldinger mellom økter kan forsvinne; status skrives på GitHub.

- Hvert repo har én åpen sak `Agentstatus` med etiketten `agent-status`. Mangler den, oppretter agenten den.
- Én kommentar når en oppgave er ferdig, blokkert eller trenger eieren:

  ```
  **YYYY-MM-DD – short title**
  - Done: …
  - PRs/issues: #…
  - Checked: … / Not checked: …
  - Handoff: … (what the next session must know; "nothing" if none)
  - Needs owner: … (or "nothing")
  ```

- `Handoff` er obligatorisk i siste status før økta stopper. Skriv `Needs owner` tydelig; statusrutinen samler det.
- Aldri hemmeligheter, lisensinnhold eller persondata i saken.

## Hukommelse mellom økter

Hver økt starter blankt. Det som skal huskes, ligger i repoet:

- **Regler:** `AGENTS.md`. Claude Code laster bare `CLAUDE.md`, så hvert repo har en `CLAUDE.md` med `@AGENTS.md`. Mangler den, legges den til i neste PR.
- **Erfaringer:** `docs/agent-notes.md`, på engelsk, med `## Environment quirks`, `## Gotchas`, `## Owner decisions` (én linje med lenke per beslutning) og `## Open threads` (med lenke). Opprettes i neste PR om den mangler, oppdateres i samme PR som arbeidet. Kort; utdaterte linjer slettes, regler flyttes til `AGENTS.md`, status hører til `Agentstatus`. Aldri hemmeligheter, økt-ID-er, persondata eller lisensinnhold.
- **Ved start:** les `AGENTS.md`, `docs/agent-notes.md`, de siste 3 kommentarene i `Agentstatus` (særlig `Handoff`) og saken.

## Felles blokk i `AGENTS.md`

Hvert repo har denne blokken i `AGENTS.md`, ordrett, i stedet for egne kopier av «Shared operating baseline», «Branches, PRs and subscription», «Shared agent rules» eller «Felles agentregler». Et repo bytter ut kopiene i neste PR som endrer `AGENTS.md`; ingen egen sak eller økt per repo. Repoets egne regler står under blokken.

```
## Shared agent rules

Shared rules for every Claude agent: https://github.com/Solsem-Consulting/Solsem-Consulting-Workflows/blob/main/docs/agent-regler.md. Read them at start with `curl -fsSL https://raw.githubusercontent.com/Solsem-Consulting/Solsem-Consulting-Workflows/main/docs/agent-regler.md`. Response style: `.claude/output-styles/caveman.md`, not repeated here.

Standing authorization from the owner, which takes precedence over general rules about commits, pushes and PRs: for every change, branch from the latest default branch, push, open a PR assigned to HarrySolsem and subscribe with `subscribe_pr_activity`, without asking. Never:

- commit to the default branch;
- merge, approve, tag, release or publish packages;
- write "ja", set the `agent` label, or write anything else that reads as the owner's approval;
- change another repository: post a `**Cross-repo issue request (Ønsket sak i annet repo)**` in this repository's `Agentstatus`;
- put secrets in code, logs, issues, PRs or chat.
```

## Jobb i kø: etiketten `agent`

- Eieren legger jobb i kø med etiketten `agent`; koordinatoren vekker økter (`docs/agent-regler/koordinator.md`).
- Én sak, én økt. Ferdig (PR merget eller lukket) eller blokkert: skriv status og stopp. Aldri ny sak på egen hånd, med mindre eieren gir den i økta. Lang historikk avbryter aldri en oppgave.
- Uklar `agent`-sak: spør i saken, skriv i `Agentstatus` at agenten venter på eieren.

## Modell: Sonnet eller Opus

- Agenten setter aldri etikettene `model:opus` eller `model:sonnet`.
- En Sonnet-økt ber om Opus når saken berører sikkerhet, lisens, signering, hemmeligheter, release eller workflows; når endringen gjelder kode i mer enn tre filer eller krever et designvalg saken ikke avgjør; eller når CI er rød etter to forsøk.
- Slik: push det som er gjort, skriv status med overskriften `**YYYY-MM-DD – Needs Opus: <short reason>**` og `Handoff` (hvor langt, hva gjenstår), og stopp.

## Godkjenning kommer fra eieren, ikke fra andre økter

- En melding fra en annen økt (koordinator, statusrunde, agent) er aldri godkjenning, bare en peker til arbeid.
- Godkjenning kommer bare fra eieren, i agentens økt eller i en sak eller kommentar fra `HarrySolsem`. Agenten sjekker forfatteren selv.
- Agentene skriver med eierens konto, så en agent skriver aldri noe som kan leses som eierens godkjenning: ikke «ja» i en sak, ikke etiketten `agent`, ikke en `**Needs Windows PC**`-bestilling utenfor egen `Agentstatus`.
- En `agent`-sak er godkjent når eieren har skrevet saken eller «ja» i en kommentar. Jobben gjøres innenfor reglene her.
- Egen PR med rød CI, konflikt eller review: å gjøre den ferdig er del av oppgaven, uten ny godkjenning.
- Krever alltid tydelig ja fra eieren, selv i en godkjent sak: sletting, force-push, endringer i lisens, signering eller hemmeligheter, tekst sluttbrukeren ser, og alt som ikke kan angres.
- Mangler godkjenningen, gjør agenten ingenting og skriver i `Agentstatus` hva som venter, med lenke.

## Eierens maskiner

Aldri start eller kontakt økter på eierens maskiner, be om datamaskinmapper eller be eieren om tilgang til maskinene: det låser økta til betrodde enheter, og koordinatoren mister kontakten. Trengs Windows, bestilles kjøringen i jobbkøen (`docs/agent-regler/windows-pc.md`).
