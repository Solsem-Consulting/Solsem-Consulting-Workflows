# Limits in cloud sessions

Topic file for [`docs/agent-regler.md`](../agent-regler.md).

- **Branches:** a cloud session cannot delete branches on GitHub (HTTP 403). Ask the owner to delete them, or to turn on "Automatically delete head branches" in the repository.
- **Windows:** WinForms tests, Windows pictures and DPAPI need Windows, which the cloud session does not have. Order the run in the [Windows PC job queue](windows-pc.md).
- **macOS, StoreKit and signing:** cannot be confirmed without a Mac or TestFlight. Say what CI checked and what remains.
