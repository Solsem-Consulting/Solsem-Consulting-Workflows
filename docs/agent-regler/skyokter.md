# Grenser i skyøkter

Emnefil til [`docs/agent-regler.md`](../agent-regler.md).

- **Grener:** en skyøkt kan ikke slette grener på GitHub (HTTP 403). Be eieren slette dem, eller slå på «Automatically delete head branches» i repoet.
- **Windows:** WinForms-tester, Windows-bilder og DPAPI trenger Windows, og det har ikke skyøkten. Bestill kjøringen i [jobbkøen for Windows-PC-en](windows-pc.md).
- **macOS, StoreKit og signering:** kan ikke bekreftes uten Mac eller TestFlight. Si hva CI har sjekket, og hva som står igjen.
