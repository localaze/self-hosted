# Localaze, self-hosted

Localaze on your own server: the platform where content owners and translators
edit strings, and the read API your apps get published strings from. This
package runs it with Docker Compose and looks after it with one command,
`./localaze`.

## What you need

- A Linux server with Docker Engine and the Compose plugin, about 2 GB of
  memory (3 GB with the bundled Keycloak) and disk for the database and its
  backups. Intel/AMD (amd64) and ARM (arm64) processors are both supported:
  Docker pulls the right images by itself.
- An HTTPS address in front of it, such as your reverse proxy or load balancer
  forwarding to the server's port. **Sign-in needs HTTPS**: browsers allow the
  secure sign-in flow only on `https://` pages and on `localhost`.
- How people sign in, one of:
  - your organisation's OpenID Connect server: Keycloak, Red Hat build of
    Keycloak, Okta, Authentik and others;
  - the Keycloak bundled here, served at `<address>/auth`;
  - nothing, for an evaluation reachable from the server itself only.
- Optionally, a licence key. Without one, Localaze runs for 14 days to be
  evaluated, then becomes read-only: nothing can be edited, but the read API
  keeps serving every published release, so your apps never break.

## Install

```sh
curl -fsSL https://github.com/localaze/self-hosted/releases/latest/download/install.sh | sh
```

or download `localaze-X.Y.Z.tar.gz` from the releases, check it against
`SHA256SUMS`, unpack it, and run `./localaze install`. Either way it checks the
machine, asks a few questions, generates its own secrets, starts, and checks
that Localaze can reach your sign-in server. Every question has an option for
unattended installs: `./localaze install --help`.

Then:

1. Point your HTTPS proxy at the server's port.
2. With your own sign-in server: register Localaze as a public client using
   the authorisation code flow with PKCE. Use `<address>/*` as redirect URI,
   post-logout redirect URI and web origin, and add an audience mapper so
   tokens carry the client id in `aud`. With the bundled Keycloak this is done
   for you.
3. Sign in as the administrator you named, open **Administration**, and
   provision the first workspace. Everyone else joins by invitation.

## Your sign-in server, in detail

| Setting in `.env` | What |
|---|---|
| `AUTH_OIDC_ISSUER` | The issuer, exactly as tokens carry it in `iss` |
| `AUTH_OIDC_CLIENT_ID` | The client registered for Localaze; tokens must carry it in `aud` |
| `AUTH_OIDC_NAME` | What the sign-in button calls it |
| `AUTH_OIDC_REQUIRED_ROLE` | Optional: a role a person must hold to use Localaze at all |
| `AUTH_OIDC_ROLES_CLAIM` | Where tokens carry roles. Keycloak: `resource_access.<client>.roles` |
| `AUTH_OIDC_TRUST_EMAIL` | `true` when the server does not set `email_verified` |
| `PLATFORM_ADMINS` | Emails of the administrators, comma separated; an address counts only when verified |

The sign-in server decides who may use Localaze. Localaze decides what each
person may do: workspace and project roles, managed by workspace owners.

## Your certificate authority

If your sign-in server, mail relay or AI model has a certificate from your
organisation's own certificate authority, Localaze cannot reach it until it
trusts that authority, and sign-in fails with "cannot be checked". Put the
root certificate, PEM, in `ca/` and run `./localaze restart api`. `./localaze
install` points here when that is the problem.

## Looking after it

| | |
|---|---|
| `./localaze status` | What is running, and whether it answers |
| `./localaze logs api` | Follow a service's log |
| `./localaze licence <key>` | Install a licence key; or paste it on Administration → Licence |
| `./localaze backup` | Dump the database into `backups/`, with the AI encryption key beside it |
| `./localaze restore <file>` | Restore a dump |
| `./localaze upgrade [X.Y.Z]` | Back up, then move to a newer version; the database migrates as it starts |
| `./localaze check-update` | Whether a newer version exists |

Back up every night, for example from the server's crontab:

```
0 2 * * * /opt/localaze/localaze backup && find /opt/localaze/backups -mtime +14 -delete
```

**Keep `.env` safe and with your backups.** It holds the database password and
the key that encrypts each project's AI provider key: without it, a restored
database's provider keys cannot be read.

Localaze never calls home. It checks its licence offline, and only
`./localaze check-update` and `./localaze upgrade` contact the internet, when
you run them.

## Without a registry

Where the server reaches neither GitHub nor `ghcr.io`, download the offline
package for its processor, which carries every image:
`localaze-offline-X.Y.Z-amd64.tar.gz` for Intel/AMD, `-arm64.tar.gz` for ARM
(`uname -m` says `x86_64` or `aarch64`). Check it against `SHA256SUMS`, carry it
in, unpack it, and run `./localaze install`; later versions go in with
`./localaze upgrade --offline localaze-offline-X.Y.Z-amd64.tar.gz` (or `-arm64`).
`./localaze` refuses a package built for the other processor.

## Checking what you run

Every image is signed by the pipeline that built it, and carries an SBOM:

```sh
cosign verify ghcr.io/localaze/api:X.Y.Z \
  --certificate-identity-regexp 'https://gitlab.com/aaset355/localaze//.*' \
  --certificate-oidc-issuer https://gitlab.com
```

## Licence

Localaze is under the Elastic License 2.0 (`LICENSE`): you may run it for your
organisation; you may not offer it to others as a hosted service. Licence keys
come from the Localaze website, where your first key is free for six months.
