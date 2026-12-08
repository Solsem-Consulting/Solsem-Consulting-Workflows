# Saker i andre repoer

Emnefil til [`docs/agent-regler.md`](../agent-regler.md). Kjerneregelen gjelder: hver agent endrer bare sitt eget repo, og oppretter aldri saker i andre repoer selv.

## Bestilling

Trengs en endring i et annet repo, ber agenten koordinatoren om å opprette saken. Bestillingen skrives som en kommentar i agentens egen `Agentstatus` med denne overskriften og disse feltene:

```
**Cross-repo issue request (Ønsket sak i annet repo)**
- Repo: Solsem-Consulting/<repo>
- Title: …
- What and why: …
- Done when: …
- Link: <issue or PR in own repo>
```

## Hva som skjer etterpå

- Koordinatoren leser `Agentstatus` i statusrunden, søker etter duplikater og oppretter saken i det andre repoet uten etiketten `agent`. Så svarer den i agentens `Agentstatus` med lenke til den nye saken. Eieren avgjør om saken skal i kø.
- Venter jobben i eget repo på saken i det andre repoet, skriver agenten det i `Agentstatus` og lar egen PR stå som utkast eller med tydelig merknad.
- Koordinatoren kan arbeide på tvers av repoer, men bare når eieren ber om det, og bare med felles regler, workflows og saker. Kode i et produktrepo endres av agenten for det repoet.
