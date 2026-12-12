This repository is for understanding code review challenges and practicing source code review for different vulnerabilities as well as different languages. 

Here you will find vulnerabilities which are already reported in the Hacker One bug crowd platform or already public (e.g. React2Shell). 
Links will be provided to validate each vulnerability in the public. 

I'm open for contribution.

## Run the challenges in GitHub Codespaces (no Docker needed)

[![Open in GitHub Codespaces](https://github.com/codespaces/badge.svg)](https://codespaces.new/spbavarva/source-code-review-challenges)

Click the button (or **Code > Codespaces > Create codespace on main**). You get
VS Code in the browser with Python, Node, Java and Go already installed. The
first start takes a few minutes.

Reading the code is enough to solve each challenge. If you also want to attack
the app yourself, start it in one terminal and send your own requests from a
second terminal (`curl` is installed). Each challenge README has a **Hands-on**
section with the commands.

| Challenge | Start the target | Port |
|---|---|---|
| 01 | `cd challenge-01/src && python3 -m uvicorn app:app --port 8000` | 8000 |
| 02 | `cd challenge-02 && npm install && npm run dev` | 3000 |
| 03 | replay the workflow steps by hand (see its README) | - |
| 04 | scratch project only, see its README (do not `npm install` in `app/`) | - |
| 05 | `cd challenge-05/app && python3 app.py` | 5000 |
| 06 | `cd challenge-06/app && javac -d out src/*.java && java -cp out Server` | 8080 |
| 07 | `cd challenge-07/app && go build -o /tmp/fleetd-agent .` | - |

Want to check your answer? Each challenge's `simulate/run.sh` runs the full proof
of concept (`bash challenge-0X/simulate/run.sh`). It is a spoiler, so try first.

> **Keep forwarded ports private.** These apps are vulnerable on purpose. Codespaces
> ports are private by default; do not switch one to Public in the Ports tab, or
> anyone with the link can attack your codespace.
>
> Stop the codespace when you are done (**Codespaces > Stop current codespace**) so
> it does not use up your free hours.

The `simulate/Dockerfile` in each challenge is still there if you prefer Docker.
