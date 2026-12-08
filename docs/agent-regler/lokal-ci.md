# Lokal CI når Actions ikke kan kjøre

Emnefil til [`docs/agent-regler.md`](../agent-regler.md).

Jobbkartet (hvilke skript som dekker hvilke workflows) står i [`docs/lokal-ci.md` i Solsem-Consulting-Ops](https://github.com/Solsem-Consulting/Solsem-Consulting-Ops/blob/main/docs/lokal-ci.md). Det kopieres ikke hit.

- Kan ikke GitHub Actions kjøre (for eksempel fordi minuttene er brukt opp), kjører agenten repoets skript i `tools/local-ci/` i stedet: i skyøkta, eller via [jobbkøen for Windows-PC-en](windows-pc.md) for det som trenger Windows.
- Skript og workflows holdes i takt. Endres en workflow, endres det tilsvarende skriptet i samme PR, og omvendt (`docs/lokal-ci.md`, avsnittet «Saker»).

## Merge uten Actions

Eierens beslutning 2026-12-01. Gjelder så lenge Actions-minuttene er brukt opp.

- En PR kan merges uten grønne GitHub-sjekker når den lokale kjøringen er gjort.
- PR-ens `## Verification` lister skriptene fra `tools/local-ci/` som er kjørt, full commit-SHA, hvor de ble kjørt (skyøkt eller PC-køen) og resultatet. Det som ikke er kjørt, listes med grunn (for eksempel macOS).
- Kommer det nye commits etter kjøringen, kjøres skriptene på nytt på den nye commiten.
- Agenter merger fortsatt aldri. Eieren merger.
- Regelen faller bort når minuttene er tilbake. Da gjelder grønne Actions-sjekker igjen.
