# Spring Boot Banking Application

Spring Boot 4.2.0 and Java 21 application with a responsive web UI, local login, two seeded INR accounts, transfers, transaction filtering, pagination and logout. 

## Repository layout

The Maven project is at the repository root. Run Maven and Docker commands from this directory.

- `pom.xml` contains the Java build configuration.
- `Dockerfile` packages the application.
- `src/main/java` contains the Spring Boot backend.
- `src/main/resources/static` contains the website.
- `src/main/resources/application.properties` contains runtime configuration.

## Build from the repository root

Use Java 21 and Maven 3.6.3 or newer. In this directory, run:

```sh
mvn clean package
java -jar target/banking-demo-0.1.0.jar --server.address=0.0.0.0
```

From a separate client, open http://PUBLIC_IP:8080, replacing PUBLIC_IP with the host public IP. Restrict TCP 8080 access to your verification client. For deployed private access, use http://PRIVATE_HOSTNAME:80 from the team network or VPN. Sign in with username `demo` and password `DemoBank2026!`. Set `DEMO_PASSWORD` before starting to override the demo password. The login page displays the default credentials as demo guidance.

**On the build server**, Jenkins already uses port 8080, so run the app on 8081 instead:

```sh
PORT=8081 BIND_ADDRESS=0.0.0.0 java -jar target/banking-demo-0.1.0.jar
```

Then open `http://PUBLIC_IP:8081`. The Java command above binds to all host interfaces for a separate-client check. `BIND_ADDRESS` and `PORT` can override the listener. Sessions expire after 30 minutes of inactivity. Use a single app instance because balances, history and retry records live in process memory. All sessions use the same demo account and data. Restarting restores the seed data. Seed transactions illustrate recent activity and do not represent a complete opening ledger.

## Docker alternative

Run these commands from this directory on your Docker machine:

```sh
docker build -t banking-demo:0.1.0 .
docker run --rm --name banking-demo -p 8080:8080 banking-demo:0.1.0
```

The build downloads Java/Maven images and Maven dependencies. The application binds port 8080 inside the container. Stop the demo using `docker stop banking-demo`. Restarting discards transfers. Google Fonts is optional and the UI falls back to locally available fonts if offline.

## Demonstration checks

1. Open the site. You should reach the login page. An incorrect password should show a readable error.
2. Sign in. Total balance should be INR 234,500, everyday INR 84,500 and savings INR 150,000.
3. Transfer INR 500 from everyday to savings. Expect INR 84,000 and INR 150,500, with total unchanged and two new history entries.
4. Filter history by each account and use pagination after several transfers.
5. Attempt a transfer exceeding the source balance. Expect rejection with balances unchanged. Zero, negative values, more than two decimal places, and identical accounts must be rejected.
6. Sign out. Opening `/api/dashboard` should return HTTP 401 and opening `/` should redirect to login.
7. Restart and verify original balances. Test the UI at desktop and mobile widths.

Transfers are synchronized in memory and use a request key to prevent duplicate processing on a retry. A maximum of 1,000 transfers per process bounds demo state. CSRF protection remains enabled for login, transfers and logout. All account data is synthetic.

## Verification status

Application sources and execution instructions are provided for user-run verification. The Maven build, running server and browser flows have not been executed in your environment. No database is required. Running the app locally needs no AWS resources; the pipeline described below does create AWS resources.

## References

- https://docs.spring.io/spring-boot/system-requirements.html
- https://docs.spring.io/spring-security/reference/servlet/authentication/passwords/form.html
- https://docs.spring.io/spring-security/reference/servlet/exploits/csrf.html

## Pipeline and infrastructure

This repository also holds everything needed to build, test, deploy and monitor the app on Kubernetes.

| Path | What it is | Details |
|---|---|---|
| `Jenkinsfile` | The CI/CD pipeline (12 stages plus success/failure email) | `docs/REPO-GUIDE.md` |
| `infra/` | Terraform for the cluster nodes, load balancer, ECR and IAM | `infra/README.md` |
| `ansible/` | Builds the kubeadm Kubernetes cluster | `ansible/README.md` |
| `chart/` | Helm chart for this app | `chart/README.md` |
| `monitoring/` | Prometheus and Grafana settings | `monitoring/README.md` |
| `src/test/` | Unit tests, run by the pipeline | |

## Reaching the deployed app

After the pipeline has run, Terraform prints the load balancer address. Get it again any time with:

```sh
cd infra && terraform output alb_dns_name
```

| What | Address |
|---|---|
| Banking app | `http://<alb-address>` (port 80) |
| Grafana | `http://<alb-address>:3000` |

The load balancer is public, so keep `allowed_cidr_blocks` in `infra/variables.tf` limited to your own IP if you can. The deployed app uses the same demo login as above, but with the password stored in the Jenkins credential `banking-demo-password`.

Start with `docs/REPO-GUIDE.md`.
Thank You!!
