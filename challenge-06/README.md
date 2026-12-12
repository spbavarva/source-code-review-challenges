# Challenge-06 - Gatekeeper Accounts API

**Difficulty:** beginner-friendly | **Language:** Java | **Bug class:** JWT signature not verified

`gatekeeper` is a small internal accounts portal. Users log in, get a token, and
send it on every request:

```
Authorization: Bearer <token>
```

The token is a JWT-style string (`header.payload.signature`). The payload says
who the user is and what role they have. Users with the `admin` role get the
admin panel; everyone else gets standard access.

## Your mission

Log in as a normal user, then get into the **admin panel** and capture the flag:

```
FLAG{...}
```

You should not be able to do this as a normal user. Find out why you can.

## Run it

In a GitHub Codespace (see the main README), or locally with a JDK:

```bash
cd challenge-06/app
javac -d out src/*.java && java -cp out Server
```

The server listens on port 8080. In Codespaces, open port 8080 from the **Ports**
tab to use the web portal in your browser. Log in with **alice / password123**.
You will see "Standard user access". Your goal is the admin panel.

## What to review

The bug is in **`app/src/TokenService.java`** (how tokens are issued and read).
`app/src/Server.java` is just the HTTP glue, and `app/web/index.html` is just the
front end. You do not need to read those to find the bug.

## How to attack it (no Burp, no proxy)

Everything you need is a terminal and the browser. The hard part is the idea, not
the typing. A helper script does the encoding for you:

```bash
cd challenge-06

# 1. See what is inside your normal token (paste the token from the web page,
#    or get one from the command line):
TOKEN=$(curl -s -X POST localhost:8080/login --data "username=alice&password=password123" | sed 's/.*"token":"//;s/".*//')
./simulate/workshop.sh decode "$TOKEN"

# 2. Build your own token from a payload you write (edit the JSON here):
./simulate/workshop.sh forge '{"sub":"alice","role":"user"}'

# 3. Send a token to the server and see what it says:
curl -s -H "Authorization: Bearer <your-token>" localhost:8080/account
```

You can also paste any token into the **"Advanced: send a custom token"** box on
the web page and hit the button, if you prefer clicking to curl.

Your job: look at step 1, decide what you would change, build that token in step
2, and send it in step 3. The helper handles all the base64 encoding so you never
touch it by hand.

## Hints

Open these one at a time, only if you are stuck.

<details><summary>Hint 1 - where to look</summary>

A token has three parts: `header.payload.signature`. The `role` the server
trusts lives in the payload. Read `TokenService.parse` and ask: which of the
three parts does it actually use?
</details>

<details><summary>Hint 2 - what is wrong</summary>

`parse` decodes the payload and reads `role` straight out of it. It never
recomputes or compares the signature (`parts[2]`). The signature is the only
thing that proves the server made the token, and nothing checks it.
</details>

<details><summary>Hint 3 - how to exploit</summary>

Decode your normal token, change `"role":"user"` to `"role":"admin"`, and forge a
new token from that payload. Leave the signature as the placeholder; the server
does not look at it. Send it to `/account`.

```bash
./simulate/workshop.sh forge '{"sub":"alice","role":"admin"}'
```
</details>

## Check your flag

```bash
./simulate/check-flag.sh 'FLAG{...}'
```

## Confirm or compare your answer

`simulate/run.sh` runs the full exploit for you, and `solution.md` explains the
root cause and the fix. Both are spoilers; try the challenge first.

```bash
bash challenge-06/simulate/run.sh
```

## Real world

This is the same mistake as real breaches where an app reads JWT claims but never
verifies the signature, so anyone can mint a token with any role:

- **CVE-2026-29000 - pac4j-jwt (CVSS 10.0):** a widely used Java security library
  accepted tokens whose signature was not properly verified, letting an attacker
  forge a token and impersonate any user, including admins. Same root cause as
  this challenge.
- **CVE-2025-61152 - python-jose:** accepted `alg: none`, meaning a token with no
  signature at all was treated as valid. A different flavour of "the signature is
  not really checked".

The fix in all of them is the same: verify the signature with the server's secret
before trusting a single claim, and decide the algorithm server-side instead of
trusting the token's own `alg` field.
