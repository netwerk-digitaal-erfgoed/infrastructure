# nde-workflow Helm Chart

Chart for running a workflow on [Argo Workflows](../../k8s/argo-workflows/README.md). It creates what a workflow needs around its WorkflowTemplate:

- a ServiceAccount the workflow pods run as, named after the release, with the permissions Argo’s executor needs and the `ghcr` pull secret
- [ConfigMaps](#configmaps), for environment variables or template parameters
- PersistentVolumeClaims that outlive a single workflow run, such as state that the next run reads ([not backed up](#backups))
- [CronWorkflows](#cronworkflows) that run the WorkflowTemplate on a schedule
- Flux [image automation](#image-automation) for the images the workflow uses.

All resources are named after the release (`<release>` or `<release>-<name>`).

The WorkflowTemplate itself is not part of the chart: it is a plain manifest next to the HelmRelease, because the steps of each workflow are too different to express as values.

## Example

`k8s/my-workflow/helmrelease.yaml`:

```yaml
apiVersion: helm.toolkit.fluxcd.io/v2
kind: HelmRelease
metadata:
  name: my-workflow
spec:
  serviceAccountName: nde
  interval: 30m
  chart:
    spec:
      chart: helm/nde-workflow
      reconcileStrategy: Revision
      sourceRef:
        kind: GitRepository
        name: nde
  values:
    configMaps:
      - name: env
        data:
          LOG_FORMAT: plain
    pvcs:
      - name: state
        size: 1Gi
    cronWorkflows:
      - name: nightly
        schedules: ['0 3 * * *']
        timezone: Europe/Amsterdam
        concurrencyPolicy: Forbid
        parameters:
          - name: image
            value: ghcr.io/netwerk-digitaal-erfgoed/my-workflow:20261217000000-0000000 # {"$imagepolicy": "nde:my-workflow"}
    images:
      - name: app
        repository: ghcr.io/netwerk-digitaal-erfgoed/my-workflow
```

`k8s/my-workflow/workflowtemplate.yaml`, named after the release so the CronWorkflows find it:

```yaml
apiVersion: argoproj.io/v1alpha1
kind: WorkflowTemplate
metadata:
  name: my-workflow
spec:
  entrypoint: main
  serviceAccountName: my-workflow # Created by the chart.
  arguments:
    parameters:
      - name: image
  templates:
    - name: main
      container:
        image: '{{workflow.parameters.image}}'
        envFrom:
          - configMapRef:
              name: my-workflow-env
        volumeMounts:
          - name: state
            mountPath: /state
  volumes:
    - name: state
      persistentVolumeClaim:
        claimName: my-workflow-state
```

## ConfigMaps

Each entry in `configMaps` becomes a ConfigMap named `<release>-<name>`.
Use it with `envFrom` for environment variables, or label it `workflows.argoproj.io/configmap-type: Parameter` to read single values into template parameters with [`configMapKeyRef`](https://argo-workflows.readthedocs.io/en/latest/configmaps/).

## CronWorkflows

Each entry in `cronWorkflows` becomes a [CronWorkflow](https://argo-workflows.readthedocs.io/en/latest/cron-workflows/) named `<release>-<name>` that runs the WorkflowTemplate named after the release (or `workflowTemplate`), with `parameters` as its arguments.
Leave `cronWorkflows` empty for a workflow that only runs when submitted by hand or through the API.

## Image automation

[nde-app](../../README.md#image-automation) sets up image automation for each of its containers. A workflow has no containers in this chart: its images are usually workflow parameters, so list them in `images` instead.
Each entry in `images` creates an ImageRepository and ImagePolicy, named `<release>` for `app` and `<release>-<name>` otherwise, with the same `flux` options as an nde-app container.
Put a `# {"$imagepolicy": "nde:<policy name>"}` marker on the parameter value in the HelmRelease, as in the example above, and Flux updates it.
Flux updates markers anywhere in `k8s/`, so the marker can also be on the default value of the parameter in the WorkflowTemplate: then workflows submitted by hand run the latest image too ([loda-pipeline](../../k8s/loda-pipeline/workflowtemplate.yaml) does this).

See [values.yaml](values.yaml) for all options.
