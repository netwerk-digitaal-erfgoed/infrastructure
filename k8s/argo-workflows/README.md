# Argo Workflows

[Argo Workflows](https://argo-workflows.readthedocs.io/) runs multi-step jobs (workflows) as pods in the `nde` namespace.
It is installed from the upstream [argo-workflows Helm chart](https://github.com/argoproj/argo-helm/tree/main/charts/argo-workflows) ([helmrelease.yaml](helmrelease.yaml)):

- the **workflow controller**, which runs Workflows and CronWorkflows;
- the **Argo server**, the API and UI at <https://workflows.netwerkdigitaalerfgoed.nl>.

To deploy a workflow, use the [nde-workflow chart](../../helm/nde-workflow/README.md).

## CRDs

SURF installs and upgrades the Argo CRDs (the minimal ones), not this repository, so the HelmRelease skips them.
They are currently at v4.1.7.
The chart’s Argo version (its `appVersion`) must match the CRDs: only upgrade the chart after SURF has upgraded the CRDs to the same Argo version.

## Namespaced install

We can only manage resources in `nde`, so the controller and server run with `--namespaced`: they only see `nde`, and their permissions are Roles, not ClusterRoles.
ClusterWorkflowTemplates are not available.

## Artifacts

Workflow [artifacts](https://argo-workflows.readthedocs.io/en/latest/walk-through/artifacts/) are stored in the `argo-workflow-artifacts` bucket of [SURF’s object store](../../README.md#object-storage), under `<workflow name>/<pod name>/`, with the account’s key from the `s3` secret.
The controller mounts that secret into the workflow pods, so their service accounts need no access to it.

The bucket must exist before the first workflow writes an artifact, and it deletes artifacts itself 30 days after they were written, the longest a workflow is kept.
Argo’s own artifact garbage collection is not used: it needs a service account per WorkflowTemplate and leaves artifacts behind when it fails.
Neither can be set from this repository, so run once:

```shell
aws --profile nde s3 mb s3://argo-workflow-artifacts
aws --profile nde s3api put-bucket-lifecycle-configuration --bucket argo-workflow-artifacts \
  --lifecycle-configuration '{"Rules": [{"ID": "expire-artifacts", "Status": "Enabled", "Filter": {"Prefix": ""}, "Expiration": {"Days": 30}}]}'
aws --profile nde s3api get-bucket-lifecycle-configuration --bucket argo-workflow-artifacts
```

The artifacts of a deleted workflow stay until the rule removes them.

Artifacts can be viewed and downloaded in the UI.
The Argo server reads them with the token of whoever asks, so `argo-user` may read the `s3` secret ([user-rbac.yaml](user-rbac.yaml)).
That secret holds the key to the whole object store account, so treat the `argo-user` token like that key.
Outside the UI, use the AWS CLI:

```shell
aws --profile nde s3 ls s3://argo-workflow-artifacts/<workflow name>/
```

## Logging in

The server uses [client auth mode](https://argo-workflows.readthedocs.io/en/latest/argo-server-auth-mode/): every request needs a Kubernetes bearer token, and the server acts with that token’s permissions.
People use the token of the `argo-user` service account ([user-rbac.yaml](user-rbac.yaml)), which may submit, stop, retry and delete workflows, and read everything else.
WorkflowTemplates and CronWorkflows are read-only: they are managed in Git.

Get the token:

```shell
kubectl -n nde get secret argo-user.service-account-token -o jsonpath='{.data.token}' | base64 -d
```

In the UI, paste `Bearer <token>` into the login box.
For the [CLI](https://argo-workflows.readthedocs.io/en/latest/walk-through/argo-cli/):

```shell
export ARGO_SERVER=workflows.netwerkdigitaalerfgoed.nl:443
export ARGO_HTTP1=true
export ARGO_NAMESPACE=nde
export ARGO_TOKEN="Bearer $(kubectl -n nde get secret argo-user.service-account-token -o jsonpath='{.data.token}' | base64 -d)"
argo list
```

To rotate the token, delete the secret; Flux recreates it and Kubernetes fills in a new token.
