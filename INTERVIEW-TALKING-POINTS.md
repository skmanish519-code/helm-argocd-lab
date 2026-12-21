# Helm and Argo CD — interview talking points

Prepared 21 Dec 2026 for Sai Manish Kodumuru. Starting point, confirmed by
Manish: **no Helm or GitOps experience yet** — this lab is how that changes,
honestly. Nothing here claims production Helm/Argo CD experience, because
there is none. Do not add Helm or GitOps to your résumé or profiles as
production skills; if you mention the lab, label it as a lab.

**Rule for using this document:** only say the "once you complete…" lines for
sessions you have actually finished. Tick the checklist at the bottom as you
go, and let it decide what you may claim.

## What Helm does (plain language)

Helm is the package manager for Kubernetes. A *chart* is a set of YAML
templates plus a `values.yaml` file of settings. `helm template` renders the
final YAML locally so you can inspect it; `helm install`/`upgrade` applies it
as a named *release* and records each revision, which gives you history and
`helm rollback`. The same chart deploys to dev and prod with different values
files, instead of maintaining copied YAML per environment.

## What Argo CD does (plain language)

Argo CD is a GitOps controller that runs inside the cluster. You give it an
*Application* object pointing at a Git repo and path. It continuously compares
the cluster with Git and reports `Synced`/`OutOfSync` and
`Healthy`/`Degraded`. With automated sync it applies Git changes by itself,
*prunes* resources deleted from Git, and *self-heals* manual changes made
directly in the cluster. Deployments become commits; rollbacks become reverts;
Git history is the audit trail. Unlike a push pipeline (Azure DevOps deploying
into the cluster), Argo CD pulls desired state from Git and reconciles
continuously — so drift is detected even between pipeline runs.

## What the lab contains

A small chart (`charts/hello-devops`) running nginx with a ConfigMap-served
page, environment values files (`values-dev.yaml`, `values-prod-like.yaml`),
an optional sample image (`app/Dockerfile`), and an Argo CD Application
(`argocd/application.yaml`) that deploys the chart from GitHub into a local
test cluster with automated sync, prune, and self-heal. The chart was linted
and rendered successfully before handover; running the sessions is the
practice part.

## Honest answer script: "Do you have Helm/GitOps experience?"

Before completing any session, say this:

> "Not in production yet. My production work is Azure DevOps YAML pipelines
> deploying to AKS, with Terraform for infrastructure. Helm and GitOps are the
> gap I'm actively closing: I've set up a hands-on lab — a Helm chart deployed
> by Argo CD from Git — and I'm working through it so I understand the model
> properly rather than just the vocabulary."

Once you complete Session 1 (Helm basics), you can add:

> "I've built and run a Helm chart myself: templating with values files per
> environment, install, upgrade, history, and rollback on a local cluster."

Once you complete Session 2 (Argo CD), you can add:

> "I've deployed that chart with Argo CD: automated sync from Git, watched a
> commit roll out on its own, and seen self-heal revert a manual change I made
> in the cluster."

Once you complete Session 3 (break and recover), you can add:

> "I've also broken it on purpose — pushed a bad image tag, watched the app go
> Degraded, and recovered by reverting the commit, which is the GitOps
> rollback model."

Always keep the boundary explicit: "lab practice, not production — but
first-hand, and it maps directly onto the AKS and pipeline work I do in
production."

## Likely questions, with plain answers

**Helm vs plain kubectl YAML?**
Plain YAML gets copied per environment and drifts. Helm templates once and
injects per-environment values, and tracks releases with revisions and
rollback. Trade-off: templating logic can get complex, so keep templates
simple and put differences in values.

**What is a values file for?**
The settings that differ between environments — replicas, image tag, resources,
feature flags — separated from the templates. Same chart, `values-dev.yaml`
vs `values-prod-like.yaml`. In the lab the page message and replica count
change this way.

**How does Helm rollback work?**
Every install/upgrade is a numbered revision stored by Helm.
`helm rollback <release> <revision>` re-applies that revision's rendered
manifests and values. (Once you complete Session 1, you have done this.)

**Push vs pull deployment — Azure DevOps vs Argo CD?**
Azure DevOps pipelines push: a job with cluster credentials runs `kubectl` or
`helm` at deploy time; between runs, nothing watches the cluster. Argo CD
pulls: a controller in the cluster watches Git and reconciles continuously,
so drift is caught and corrected, and the pipeline no longer needs direct
cluster access. Many teams still use CI for build/test/scan and image
publishing, then let Argo CD handle deployment.

**What do prune and self-heal mean?**
Prune: resources removed from Git are deleted from the cluster. Self-heal:
manual changes in the cluster are reverted to match Git. Together they make
Git the single source of truth — the fix for any change is a commit.

**How would you roll back with Argo CD?**
Revert the commit in Git; Argo CD syncs the previous state. You can also pin
the Application to an older revision temporarily, but the clean GitOps answer
is the revert, because Git stays truthful. (Once you complete Session 3, you
have done the revert version.)

**Where do secrets fit?**
Not in plain Git. Common patterns are sealed/encrypted secrets or an external
secrets operator syncing from a vault — in Azure terms, Key Vault is the
natural source, which connects to experience you already have. The lab
deliberately contains no secrets.

**How does this relate to your Terraform experience?**
Same declarative idea, different layer: Terraform declares infrastructure
(Landing Zones, networking, the AKS cluster itself); Helm declares the
workloads running on it; Argo CD keeps those workloads matching Git. Being
able to draw that boundary clearly is a strong answer for lead roles.

## Checklist — tick only what you actually did

- [ ] Session 1: `helm lint` and `helm template` (default + both values files)
- [ ] Session 1: installed the chart and opened the page
- [ ] Session 1: upgraded with changed values and saw the rollout
- [ ] Session 1: viewed `helm history` and rolled back
- [ ] Session 2: installed Argo CD in the test cluster
- [ ] Session 2: applied the Application and saw it reach Synced/Healthy
- [ ] Session 2: pushed a Git change and watched Argo CD deploy it
- [ ] Session 2: created drift manually and watched self-heal revert it
- [ ] Session 3: pushed a bad image tag and saw the app go Degraded
- [ ] Session 3: recovered by reverting/fixing the commit
- [ ] Optional: prune demo with the Ingress toggle
- [ ] Optional: built `app/Dockerfile` and pointed the chart at my own image

Date completed: __________  (fill in per session; bring this honesty to the
interview — it is the point.)
