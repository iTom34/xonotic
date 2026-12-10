# Hi there :wave:

This project is a docker image of Xonotic, an open source FPS game: the official
release's dedicated server, nothing else (`itom34/xonotic:<version>` and `:latest`).

## Run a server
You need two files:

- `docker-compose.yml`: use the one in this repository.
- `xonotic/data/server.cfg`: the server configuration. Start from `server.cfg.example`.

To run the server `docker compose up -d`
To stop the server `docker compose down`
To pull the latest version of the image `docker compose pull`

The server writes its ID key and logs into `xonotic/` too.

## How the image is built
`.github/workflows/update.yml` checks https://dl.xonotic.org/ every Monday. When a
new release is listed, `build.sh`:

1. downloads the release zip and verifies it against the published sha512;
2. keeps only what the dedicated server needs (game data, key, Linux server binary);
3. builds the image and runs `test.sh`: the server must answer a status query with
   the right version, a loaded map, the test `server.cfg` and player ID crypto,
   and stop cleanly on `docker stop`;
4. pushes the image only if the test passed, then commits the new `VERSION`.

Pull requests that touch the image are built and tested, never pushed. The
workflow can also be run by hand with *force* to rebuild the current version
(for example to pick up Ubuntu security updates).

Locally: `./build.sh` builds and tests the version in `VERSION`;
`./build.sh --push` also pushes (after `docker login`).

Enjoy :smiley:
