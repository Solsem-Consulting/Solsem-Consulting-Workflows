# Koordinatoren: kø, økter og modell

Emnefil til [`docs/agent-regler.md`](../agent-regler.md). Beskriver hva koordinatoren gjør, så agentene vet hva de kan vente seg.

## Jobb i kø

- Eieren legger jobb i kø ved å opprette en sak med etiketten `agent` i repoet.
- Når eieren ber koordinatoren om status, starter koordinatoren en agentøkt for repoet når den finner minst ett av disse:
  - en `agent`-sak, godkjent av eieren, som ikke allerede har en åpen PR
  - en agent-PR med rød CI, merge-konflikt eller review-kommentar fra et menneske som ikke er besvart
- Høyst fire agenter vekkes per runde. Resten venter til neste runde.
- Den daglige statusrutinen (claude.ai Routines) skriver bare et sammendrag. Den vekker ingen agenter.
- Én sak, én økt: hver gang en agent vekkes for en sak, starter koordinatoren en ny økt for akkurat den saken, og arkiverer den når saken er ferdig eller blokkert. Har økta passert omtrent 200 000 tokens når oppgaven er ferdig, arkiveres den, og neste sak går til en ny økt.

## Modell

- Koordinatoren starter hver agentøkt på Opus eller Sonnet, ut fra saken. Eieren kan bestemme modellen med etiketten `model:opus` eller `model:sonnet` på saken.
- Skriver en Sonnet-økt `**YYYY-MM-DD – Needs Opus: …**`, starter koordinatoren en ny økt på Opus for samme sak og gren.
- Haiku brukes ikke til agentøkter.

## Saker i andre repoer

Se [`annet-repo.md`](annet-repo.md).
