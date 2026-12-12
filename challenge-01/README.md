# Challenge-01

This repository contains a minimal backend service used to enforce usage limits for a SaaS-style feature.

The service tracks per-user credits and allows users to perform an action that consumes credits.  
Credits are intended to limit how frequently a user can perform the action.

The codebase includes:
- A simple API layer
- A quota management module
- An in-memory datastore used to simulate persistence

### Expected Behavior

- Each user has a fixed number of credits.
- Performing an action should consume one credit.
- Once credits are exhausted, further actions should not be allowed.
- The system exposes helper endpoints used by a client to check availability and perform actions.

### Goal

Review the source code under `src/` and reason about whether the system correctly enforces usage limits under all conditions.

## Hands-on (optional)

Reading the code is enough to solve this, but you can also attack it yourself.
In a GitHub Codespace (see the main README) everything below is already installed.

```bash
cd challenge-01/src
python3 -m uvicorn app:app --port 8000
```

In a second terminal (`user-123` starts with 3 credits):

```bash
curl -H "X-User-Id: user-123" http://127.0.0.1:8000/credits
```

