{{/*
Name of the chart, truncated to 63 characters (Kubernetes name limit).
*/}}
{{- define "hello-devops.name" -}}
{{- .Chart.Name | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Full name for resources: <release>-<chart>, unless the release already
contains the chart name.
*/}}
{{- define "hello-devops.fullname" -}}
{{- if contains .Chart.Name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name .Chart.Name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}

{{/*
Common labels applied to every resource.
*/}}
{{- define "hello-devops.labels" -}}
app.kubernetes.io/name: {{ include "hello-devops.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version }}
{{- end }}

{{/*
Selector labels: these must stay stable, because the Service finds pods by them.
*/}}
{{- define "hello-devops.selectorLabels" -}}
app.kubernetes.io/name: {{ include "hello-devops.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}
