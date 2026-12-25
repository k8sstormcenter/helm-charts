{{/*
Expand the name of the chart.
*/}}
{{- define "bob-daemon.name" -}}
{{- default "bob-daemon" .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "bob-daemon.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default "bob-daemon" .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "bob-daemon.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common annotations
*/}}
{{- define "bob-daemon.annotations" -}}
{{- range $k, $v := .Values.additionalAnnotations }}
{{ $k }}: {{ $v | toString | quote }}
{{- end }}
{{- end }}

{{- define "bob-daemon.createsPullSecret" -}}
{{- if and .Values.imagePullSecrets .Values.imagePullSecret.server .Values.imagePullSecret.username .Values.imagePullSecret.password -}}
true
{{- end -}}
{{- end }}

{{- define "bob-daemon.dockerconfigjson" -}}
{{ printf "{\"auths\":{\"%s\":{\"username\":\"%s\",\"password\":\"%s\",\"email\":\"%s\",\"auth\":\"%s\"}}}"
    .Values.imagePullSecret.server
    .Values.imagePullSecret.username
    .Values.imagePullSecret.password
    .Values.imagePullSecret.email
    (printf "%s:%s" .Values.imagePullSecret.username .Values.imagePullSecret.password | b64enc) | b64enc }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "bob-daemon.labels" -}}
helm.sh/chart: {{ include "bob-daemon.chart" . }}
{{ include "bob-daemon.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | replace "+" "_" | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/part-of: bob
app: {{ .app }}
tier: {{ .tier }}
sbob/ignore: "true"
{{- if .Values.additionalLabels }}
{{ toYaml .Values.additionalLabels }}
{{- end }}
{{- end }}

{{/*
Pod labels: the common labels without chart and app version, so a version-only bump does not restart the pod
*/}}
{{- define "bob-daemon.podLabels" -}}
{{ include "bob-daemon.selectorLabels" . }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/part-of: bob
app: {{ .app }}
tier: {{ .tier }}
sbob/ignore: "true"
{{- if .Values.additionalLabels }}
{{ toYaml .Values.additionalLabels }}
{{- end }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "bob-daemon.selectorLabels" -}}
app.kubernetes.io/name: {{ include "bob-daemon.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/component: {{ .app }}
{{- end }}

{{/*
Resolve priorityClassName for a component with customScheduling fallback.
Usage: {{ include "bob-daemon.priorityClassName" (dict "component" .Values.<component> "global" .Values.customScheduling) }}
*/}}
{{- define "bob-daemon.priorityClassName" -}}
{{- if .component.priorityClassName }}
priorityClassName: {{ .component.priorityClassName }}
{{- else if .global.priorityClassName }}
priorityClassName: {{ .global.priorityClassName }}
{{- end }}
{{- end }}

{{/*
Convert a Kubernetes memory string (e.g. "1Gi", "512Mi", "2147483648") to bytes
as a float. Adapted from traefik.convertMemToBytes — supports SI (k/M/G/T/P/E)
and IEC (Ki/Mi/Gi/Ti/Pi/Ei) prefixes plus the milli (m) suffix and bare numbers.

Usage: {{ include "bob-daemon.convertMemToBytes" "1Gi" }}
*/}}
{{- define "bob-daemon.convertMemToBytes" }}
  {{- $mem := . -}}
  {{- if hasSuffix "Ei" $mem -}}
    {{- $mem = mulf (trimSuffix "Ei" $mem | float64) 0x1p60 -}}
  {{- else if hasSuffix "E" $mem -}}
    {{- $mem = mulf (trimSuffix "E" $mem | float64) 1e18 -}}
  {{- else if hasSuffix "Pi" $mem -}}
    {{- $mem = mulf (trimSuffix "Pi" $mem | float64) 0x1p50 -}}
  {{- else if hasSuffix "P" $mem -}}
    {{- $mem = mulf (trimSuffix "P" $mem | float64) 1e15 -}}
  {{- else if hasSuffix "Ti" $mem -}}
    {{- $mem = mulf (trimSuffix "Ti" $mem | float64) 0x1p40 -}}
  {{- else if hasSuffix "T" $mem -}}
    {{- $mem = mulf (trimSuffix "T" $mem | float64) 1e12 -}}
  {{- else if hasSuffix "Gi" $mem -}}
    {{- $mem = mulf (trimSuffix "Gi" $mem | float64) 0x1p30 -}}
  {{- else if hasSuffix "G" $mem -}}
    {{- $mem = mulf (trimSuffix "G" $mem | float64) 1e9 -}}
  {{- else if hasSuffix "Mi" $mem -}}
    {{- $mem = mulf (trimSuffix "Mi" $mem | float64) 0x1p20 -}}
  {{- else if hasSuffix "M" $mem -}}
    {{- $mem = mulf (trimSuffix "M" $mem | float64) 1e6 -}}
  {{- else if hasSuffix "Ki" $mem -}}
    {{- $mem = mulf (trimSuffix "Ki" $mem | float64) 0x1p10 -}}
  {{- else if hasSuffix "k" $mem -}}
    {{- $mem = mulf (trimSuffix "k" $mem | float64) 1e3 -}}
  {{- else if hasSuffix "m" $mem -}}
    {{- $mem = divf (trimSuffix "m" $mem | float64) 1e3 -}}
  {{- end }}
{{- $mem }}
{{- end }}

{{/*
Compute GOMEMLIMIT as a percentage of a memory limit string.
Returns a string formatted as "<N>MiB" suitable for the Go runtime.

Usage:
  {{ include "bob-daemon.gomemlimit" (dict "memory" .Values.foo.resources.limits.memory "percentage" .Values.foo.gomemlimitPercentage) }}
*/}}
{{- define "bob-daemon.gomemlimit" }}
{{- $percentage := .percentage -}}
{{- $bytes := include "bob-daemon.convertMemToBytes" .memory | mulf $percentage -}}
{{- printf "%dMiB" (divf $bytes 0x1p20 | floor | int64) -}}
{{- end }}

{{- define "bob-daemon.hostRuleTags" -}}
{{- if has .id .hostRules -}}
{{- if not .hasK8s -}}
{{- printf "\n        - \"context:kubernetes\"" -}}
{{- end -}}
{{- if not .hasHost -}}
{{- printf "\n        - \"context:host\"" -}}
{{- end -}}
{{- end -}}
{{- end -}}
