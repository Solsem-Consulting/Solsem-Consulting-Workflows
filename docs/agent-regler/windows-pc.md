# Windows-PC: jobbkø

Emnefil til [`docs/agent-regler.md`](../agent-regler.md). Kjerneregelen gjelder: en agent starter eller kontakter aldri økter på eierens maskiner, ber aldri om datamaskinmapper og ber aldri eieren om tilgang til maskinene.

Eieren har en Windows-PC med en jobbkø: en planlagt oppgave på PC-en som leser bestillinger i statussakene og kjører dem. Agentene bestiller via sin egen `Agentstatus`. Eieren har også en egen PC-økt, men den er bare for koordinatoren. Kontakt med eierens maskiner låser økta til betrodde enheter for godt, og da kan koordinatoren ikke lenger nå den.

## Bestilling

Én kommentar i egen `Agentstatus` med denne formen:

```
**Needs Windows PC**
- Ref: <branch or full commit SHA>
- Commands:
  1. <command>
  2. <command>
- Report: <what to return, e.g. test counts, exit codes, which pictures>
```

- Bruk full commit-SHA (`git rev-parse HEAD`) som `Ref`.
- Jobbkøen sjekker statussakene jevnlig, kjører bestillingen og svarer i samme sak med en kommentar som starter med `**Windows PC result**` og lenker til bestillingen. Det skjer bare når PC-en er på. Agenten leser svaret.

## Hva køen kjører

- Tillatte kommandoer: `git clone` (bare inn i køens egen mappe, og bare `https://github.com/Solsem-Consulting/<repo>`), `git fetch`, `git worktree`, `dotnet restore/build/test/publish/run`, `dotnet tool run docfx`, `pwsh -File tools/*.ps1` og skjermbildeverktøyene i repoet. Køen bruker egne kloner i sin egen mappe og kjører alltid i en egen worktree fra `Ref`, aldri i eierens kloner.
- Aldri i en bestilling: push, commit, tag, release, sletting utenfor worktreen, nettverkskall som laster opp eller sender noe, eller lesing av lisensfiler, `*.local.ps1` eller andre hemmeligheter. Jobbkøen avviser slike bestillinger med en kommentar.
- Bare bestillinger skrevet av HarrySolsem i private repoer kjøres. Bestillinger i offentlige repoer kjøres ikke.
- Resultater som krever endring i koden, gjør agenten selv i sin egen gren etterpå.
