# Helm and Argo CD practice lab

A small hands-on lab for someone who already knows Kubernetes and Azure DevOps
(for example, running AKS workloads and YAML pipelines) but has not used Helm
or GitOps yet. Three short sessions, a local test cluster, no paid cloud
resources, and no production credentials.

> **Honest framing:** finishing this lab is *practice*, not production
> experience. It gives you real, first-hand understanding you can talk about
> honestly in interviews — "I built and ran a Helm chart and deployed it with
> Argo CD in a lab" — not "I run Helm/Argo CD in production." Keep that line
> clear; interviewers respect it.

## What Helm and Argo CD actually do

**Helm is a package manager and templating tool for Kubernetes.** Instead of
copying raw YAML for every environment, you write templates once (a *chart*)
and fill in the differences from a values file. `helm install` renders the
templates with your values and applies the result as a named *release*.
Helm keeps a history of each release, so `helm upgrade` and `helm rollback`
are built in. Think of it like a parameterised deployment package — similar
in spirit to how you already parameterise Azure DevOps pipelines and Terraform
modules, but for Kubernetes manifests.

**Argo CD is a GitOps controller.** You tell it "the desired state of this app
lives in this Git repo, at this path." Argo CD continuously compares the
cluster with Git and, if you enable automated sync, applies any difference:
a commit to Git becomes a deployment, a manual change in the cluster gets
reverted (*self-heal*), and resources deleted from Git get deleted from the
cluster (*prune*). The shift from Azure DevOps push-style pipelines: instead
of a pipeline pushing changes into the cluster, an agent in the cluster pulls
the desired state from Git and keeps reconciling toward it.

Used together — as in this lab — the chart lives in Git, and Argo CD renders
it with Helm and keeps the cluster matching Git.

## Repo layout

```
.
├── README.md                  ← this walkthrough
├── INTERVIEW-TALKING-POINTS.md
├── app/                       ← optional sample image (Dockerfile + page)
├── charts/hello-devops/       ← the Helm chart
│   ├── Chart.yaml             ← chart name/version metadata
│   ├── values.yaml            ← default settings you can override
│   └── templates/             ← Deployment, Service, ConfigMap, Ingress, helpers
├── values-dev.yaml            ← example environment overrides
├── values-prod-like.yaml      ← example "prod-like" overrides (still a lab)
└── argocd/
    └── application.yaml       ← tells Argo CD what to deploy, from where
```

The app itself is deliberately boring: stock `nginx` serving one page whose
text comes from a ConfigMap that the chart generates from `config.message` in
values. That makes changes easy to see — change the message, and you can watch
Helm upgrade the release or Argo CD sync the commit. `app/Dockerfile` is there
only if you later want to practise building and pushing your own image and
pointing `image.repository` at it; the lab does not need it.

## Prerequisites

- A **local test cluster**: [kind](https://kind.sigs.k8s.io/) or
  [minikube](https://minikube.sigs.k8s.io/) on your own machine is ideal.
  Any throwaway test cluster works. Do **not** use a work/production cluster
  or production credentials for this.
- `kubectl` pointed at that test cluster (`kubectl config current-context`
  to check where you are before running anything).
- Helm 3 (`helm version`).
- For session 2: this repo pushed to GitHub
  (`https://github.com/skmanish519-code/helm-argocd-lab`) so Argo CD can read
  it. A public repo needs no credentials in Argo CD, which keeps the lab simple.

Create a cluster if you need one:

```bash
kind create cluster --name helm-lab
kubectl config use-context kind-helm-lab
```

Clean up at the end with `kind delete cluster --name helm-lab`.

---

## Session 1 — Helm basics: render, install, change, roll back (~30 min)

Work from the repo root.

**1. Lint and render the chart without touching the cluster**

```bash
helm lint charts/hello-devops
helm template hello-devops charts/hello-devops -n hello-devops
```

*Observe:* lint passes; template prints the final YAML (ConfigMap, Service,
Deployment) with values already substituted. *Proves:* templating happens on
your machine first — you can always see exactly what Helm would apply.

**2. Render with different values**

```bash
helm template hello-devops charts/hello-devops -f values-dev.yaml | grep -A2 "<h1>"
helm template hello-devops charts/hello-devops -f values-prod-like.yaml | grep replicas
```

*Observe:* the page message changes with `values-dev.yaml`; replicas become 3
with `values-prod-like.yaml`. Same chart, different environments — this is the
core Helm idea. *Proves:* environment differences belong in values files, not
in copied YAML.

**3. Install it**

```bash
helm upgrade --install hello-devops charts/hello-devops \
  -n hello-devops --create-namespace
kubectl -n hello-devops get pods,svc,configmap
kubectl -n hello-devops port-forward svc/hello-devops 8080:80
```

Open http://localhost:8080. *Observe:* the default message, plus the release
name/namespace/chart version printed on the page. `helm -n hello-devops list`
and `helm -n hello-devops status hello-devops` show the release Helm is
tracking. *Proves:* a release is a named, tracked installation — not just
`kubectl apply` and forget.

**4. Change a value and upgrade**

```bash
helm upgrade hello-devops charts/hello-devops -n hello-devops \
  --set config.message="Changed with helm upgrade" --set replicaCount=2
kubectl -n hello-devops get pods -w   # watch the rollout, Ctrl-C to stop
```

Refresh the page (restart the port-forward if needed). *Observe:* new pods
roll out — the Deployment carries a checksum of the ConfigMap, so a page
change triggers a rollout — and the new message is served by 2 replicas.
*Proves:* upgrades are declarative: you state the new desired values, Helm
works out the diff.

**5. Look at history and roll back**

```bash
helm -n hello-devops history hello-devops
helm -n hello-devops rollback hello-devops 1
```

*Observe:* history lists each revision with its status; after rollback the
page shows the original message and 1 replica again. *Proves:* every upgrade
is a revision you can return to — the safety net you would want in real use.

Optional: `helm -n hello-devops uninstall hello-devops` before session 2, so
Argo CD owns the app cleanly from the start. (If you skip this, Argo CD will
adopt the same-named resources, but a clean start makes sync behaviour easier
to read.)

## Session 2 — Argo CD: Git becomes the source of truth (~30–40 min)

**1. Install Argo CD into the test cluster**

```bash
kubectl create namespace argocd
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
kubectl -n argocd rollout status deploy/argocd-server
```

*Observe:* Argo CD's own pods coming up in the `argocd` namespace.
*Proves:* Argo CD is just workloads in the cluster — a controller plus a UI/API.

**2. Open the UI (optional but very helpful for learning)**

```bash
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath='{.data.password}' | base64 -d; echo
kubectl -n argocd port-forward svc/argocd-server 8081:443
```

Open https://localhost:8081, user `admin`, password from the command above
(accept the self-signed certificate warning — it is your local lab).
*Observe:* an empty applications list. This password is for the lab only;
never reuse lab credentials anywhere real.

**3. Apply the Application**

Read `argocd/application.yaml` first — every field is commented. In plain
language it says: watch `charts/hello-devops` on the `main` branch of
`https://github.com/skmanish519-code/helm-argocd-lab`, render it as a Helm
chart, deploy it into the `hello-devops` namespace of this cluster, create
that namespace if needed, and keep it synced automatically — including
deleting resources removed from Git (*prune*) and undoing manual changes
(*self-heal*).

```bash
kubectl apply -f argocd/application.yaml
kubectl -n argocd get application hello-devops -w
```

*Observe:* status moves to `Synced` / `Healthy`; in the UI you can see the
resource tree (Application → Deployment/Service/ConfigMap → pods). Check the
page again on port 8080. *Proves:* you deployed by declaring intent in Git,
not by running a pipeline against the cluster.

**4. Make a Git change and watch it deploy itself**

Edit `config.message` in `charts/hello-devops/values.yaml`, commit, and push
to `main`. Then watch:

```bash
kubectl -n argocd get application hello-devops -w
kubectl -n hello-devops get pods -w
```

*Observe:* within a few minutes (Argo CD polls Git periodically; the UI's
Refresh button forces a check) the app goes `OutOfSync`, then syncs, pods roll,
and the page shows your new message. You ran no deploy command.
*Proves:* the GitOps loop — commit is the deployment trigger, and Git history
is your deployment history and audit trail.

**5. Create drift and watch self-heal undo it**

```bash
kubectl -n hello-devops scale deploy/hello-devops --replicas=5
kubectl -n hello-devops get deploy hello-devops -w
```

*Observe:* replicas jump to 5, then Argo CD notices the cluster no longer
matches Git and scales it back to the value in the chart.
*Proves:* self-heal makes manual cluster changes temporary by design — the
fix for a real change is always a commit, which is exactly the discipline
GitOps is selling.

## Session 3 — Break it safely and recover (~20 min)

**1. Ship a bad image tag through Git**

Change `image.tag` in `charts/hello-devops/values.yaml` to `does-not-exist`,
commit, and push.

*Observe:* Argo CD syncs (Git is still the truth), but pods go
`ImagePullBackOff` and the app turns `Degraded` in Argo CD; the old pods keep
serving during the failed rollout, so the page may still load.
`kubectl -n hello-devops describe pod <pod>` shows the pull error.
*Proves:* GitOps does not stop bad changes — it makes them visible, attributable
to a commit, and easy to revert. Validation (CI checks, image scanning) still
belongs before merge, just like your Azure DevOps quality gates.

**2. Recover by reverting the commit**

```bash
git revert HEAD   # or fix the tag back to 1.27-alpine and commit
git push
```

*Observe:* Argo CD syncs the fix, pods recover, app returns to `Healthy`.
*Proves:* rollback in GitOps = revert in Git. Compare this with session 1's
`helm rollback`: same goal, different mechanism — worth being able to explain
both.

**3. (Optional) Prune in action**

Temporarily set `ingress.enabled: true` in values, push, and watch an Ingress
appear; set it back to `false`, push, and watch Argo CD delete it.
*Proves:* prune removes what Git no longer declares, so the cluster does not
accumulate orphaned resources.

**Cleanup**

```bash
kubectl delete -f argocd/application.yaml
kind delete cluster --name helm-lab
```

## What to do next (after the lab)

- Point the Application at `values-dev.yaml`
  (`helm.valueFiles: [../../values-dev.yaml]`) and repeat session 2's Git
  change — that is how one chart serves multiple environments under GitOps.
- Build `app/Dockerfile`, push the image to a registry you control, and set
  `image.repository`/`image.tag` in values.
- Read about Argo CD ApplicationSets and sync waves, and Helm chart
  dependencies — only after the basics above feel obvious.

Then tick off what you actually did in `INTERVIEW-TALKING-POINTS.md` — and
only that.
