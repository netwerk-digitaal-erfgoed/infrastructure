{{/*
Expand the name of the workflow.
Defaults to the release name (which equals the HelmRelease metadata.name in Flux).
*/}}
{{- define "nde-workflow.name" -}}
{{- .Values.nameOverride | default .Release.Name | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified workflow name.
Defaults to the release name (which equals the HelmRelease metadata.name in Flux).
*/}}
{{- define "nde-workflow.fullname" -}}
{{- .Values.fullnameOverride | default .Release.Name | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "nde-workflow.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "nde-workflow.labels" -}}
helm.sh/chart: {{ include "nde-workflow.chart" . }}
{{ include "nde-workflow.selectorLabels" . }}
app: {{ include "nde-workflow.fullname" . }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "nde-workflow.selectorLabels" -}}
app.kubernetes.io/name: {{ include "nde-workflow.name" . }}
{{- end }}

{{/*
Generate flux resource name for an image.
Args: (fluxNameOverride, fullname, imageName)
The same naming as nde-app.fluxName: the release name for app, else <fullname>-<name>.
*/}}
{{- define "nde-workflow.fluxName" -}}
{{- $override := index . 0 -}}
{{- $fullname := index . 1 -}}
{{- $imageName := index . 2 -}}
{{- if $override -}}
{{- $override -}}
{{- else if eq $imageName "app" -}}
{{- $fullname -}}
{{- else -}}
{{- printf "%s-%s" $fullname $imageName -}}
{{- end -}}
{{- end }}

{{/*
API version of Flux’s image automation resources: v1 where the cluster serves
it (Flux 2.7 and later; 2.10 dropped v1beta2), v1beta2 on older clusters.
*/}}
{{- define "nde-workflow.imageApiVersion" -}}
{{- if .Capabilities.APIVersions.Has "image.toolkit.fluxcd.io/v1" -}}
image.toolkit.fluxcd.io/v1
{{- else -}}
image.toolkit.fluxcd.io/v1beta2
{{- end -}}
{{- end }}
