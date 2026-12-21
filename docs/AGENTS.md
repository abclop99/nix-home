# Documentation directory

This directory holds active documentation that does not belong beside the code
or in the root `AGENTS.md`. Do not place archival material here.

Follow the [Documentation Guidelines](/AGENTS.md#documentation-guidelines). The
rules below add directory-specific conventions.

## Layout

- Organize documents into topic directories.
  - Keep only `AGENTS.md` directly in this directory; put every document,
    including a single-document topic, in a topic directory.
  - Use one directory per topic; avoid catch-all directories such as `misc/` or
    `notes/`.
  - Choose topic directories that anticipate related additions so later
    documents can fit without reorganizing the layout.
  - Avoid deeply nested directory chains that do not group related documents.
- Name topic directories and files in `kebab-case` after their subject, except
  for the conventional `README.md` and `AGENTS.md` names.
  - Omit dates and version numbers from document names.
- `README.md` is optional. Add one when a topic needs an overview or shared
  entry point, not as boilerplate.
- Keep images and other assets beside the Markdown files that reference them.

## Navigation

- Link a document from the code, entry point, or parent document it supports
  rather than maintaining a file index.
- Link each document to the code or configuration it describes.

## Lifecycle

- Move rationale into the module comment when it applies to one module, and
  remove the standalone document.
