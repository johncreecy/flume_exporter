# Contributing

This is a small hobby project. Issues are welcome. For pull requests, please open an issue first so we can talk about it before you spend time on it.

## Bugs and ideas

Open an issue and say what you expected and what happened. Redact tokens, passwords and device IDs from anything you paste, such as logs and metrics.

For a security problem, do not open an issue. Report it privately, see [SECURITY.md](SECURITY.md).

## Pull requests

- Keep it small and focused on one change.
- Add or update a test when behavior changes.
- Run the checks before you send it. They run in a container, so you only need Docker:

  ```bash
  scripts/build.sh test
  ```

  It runs `gofmt`, `go vet` and `go test`.

I look at things when I have time, and I may decline a change that does not fit the project.

## License

By contributing you agree that your work is released under the [MIT license](LICENSE).
