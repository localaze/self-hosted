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

## Behind your reverse proxy

Set `TRUSTED_PROXIES` in `.env` to your proxy's address or network (for
example `10.0.0.5` or `10.0.0.0/24`), then `./localaze restart web`. The web
container then takes the caller's address from the proxy's `X-Forwarded-For`
(`REAL_IP_HEADER` for another header); unset, every request seems to come from
the proxy, and the API's rate limit is shared by everyone. A client's own
`X-Forwarded-For` is never trusted from anywhere else.

Once the address is HTTPS for good, `HSTS_MAX_AGE=31536000` makes browsers
insist on it. `CSP_CONNECT_SRC` adds origins to the page's Content-Security-
Policy if you add something the defaults do not allow.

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
| `./localaze backup` | Dump the database into `backups/`, and its AI encryption key into `keys/` (below) |
| `./localaze restore <file>` | Restore a dump (`--identity <file>` for an encrypted one) |
| `./localaze upgrade [X.Y.Z]` | Back up, then move to a newer version; the database migrates as it starts |
| `./localaze check-update` | Whether a newer version exists |
| `./localaze keycloak-admin` | How to reach the bundled Keycloak's admin console |

**The bundled Keycloak's admin console is not on the public address.** Your
address serves only what signing in needs (the `localaze` realm and its
pages); `/auth/admin` and the `master` realm answer 404 there. The console
answers on the server itself, on `127.0.0.1:8180` (`KEYCLOAK_ADMIN_PORT`).
From your own computer:

```sh
ssh -L 8180:127.0.0.1:8180 <your server>
# then open http://localhost:8180/auth/admin/ and sign in as admin,
# with KEYCLOAK_ADMIN_PASSWORD from .env
```

`./localaze` refuses to start the bundled Keycloak while
`KEYCLOAK_ADMIN_PASSWORD` or `KEYCLOAK_DB_PASSWORD` is empty in `.env`.

## Backups

Back up every night, for example from the server's crontab:

```
0 2 * * * /opt/localaze/localaze backup && find /opt/localaze/backups -mtime +14 -delete
```

Each backup writes the database dump to `backups/` and, separately, the AI
encryption key it was taken under to `keys/`. A copy of `backups/` alone
therefore does not carry the key to the AI provider keys inside it.

**Encrypt them.** A dump is the whole database. Install
[age](https://age-encryption.org) on the server, make a key pair on another
machine, and put only the public half in `.env`:

```sh
age-keygen -o localaze-backup.key    # on your machine: keep it offline
age-keygen -y localaze-backup.key    # prints age1...
echo 'BACKUP_AGE_RECIPIENT=age1...' >> /opt/localaze/.env
```

From then on `./localaze backup` writes `*.dump.age` and `*.keys.age`, and
refuses to write a plain dump if age is missing. To restore one, bring the
identity file to the server for the moment it takes:

```sh
./localaze restore --identity localaze-backup.key backups/localaze-<when>.dump.age
```

**Copy them off the server**, to a storage box or bucket your organisation
backs up, and keep `keys/` and `.env` in a different place from the dumps:
`.env` holds the database password and the key that encrypts each project's AI
provider key. Without it, a restored database's provider keys cannot be read;
with it beside the dumps, anyone holding the copy can read them.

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

Each release's `SHA256SUMS` and `localaze-X.Y.Z.tar.gz` are signed by the
pipeline that built them (`*.sigstore.json` beside each). The installer and
`./localaze upgrade` check the signature when
[cosign](https://docs.sigstore.dev/cosign/system_config/installation/) is
installed, and stop if it does not verify; without cosign they check the
checksum only and say so. `LOCALAZE_REQUIRE_SIGNATURE=1` makes a missing cosign
an error. By hand:

```sh
cosign verify-blob --bundle SHA256SUMS.sigstore.json \
  --certificate-identity-regexp '^https://gitlab\.com/aaset355/localaze//' \
  --certificate-oidc-issuer https://gitlab.com SHA256SUMS
sha256sum -c --ignore-missing SHA256SUMS
```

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
