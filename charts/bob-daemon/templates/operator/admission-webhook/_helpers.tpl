{{- define "bob-admission.name" -}}
bob-admission-webhook
{{- end }}

{{- define "bob-admission.clusterScopedName" -}}
{{- printf "%s-%s" (include "bob-admission.name" .) .Values.namespace | trunc 63 | trimSuffix "-" -}}
{{- end }}

{{- define "bob-admission.secretName" -}}
{{- $strategy := include "bob-daemon.certificates.strategy" . }}
{{- if eq $strategy "initContainer" -}}
{{- printf "%s-tls-init" (include "bob-admission.name" .) -}}
{{- else -}}
{{- printf "%s-tls" (include "bob-admission.name" .) -}}
{{- end -}}
{{- end }}

{{- define "bob-admission.caSecretName" -}}
{{- printf "%s-ca" (include "bob-admission.name" .) -}}
{{- end }}

{{- define "bob-admission.svcDomainName" -}}
{{- printf "%s.%s.svc" (include "bob-admission.name" .) .Values.namespace -}}
{{- end }}

{{- define "bob-admission.certificateData" -}}
{{- if not .Values.global._admissionCertData -}}
  {{- $svcDomainName := (include "bob-admission.svcDomainName" .) -}}
  {{- $ca := dict "Key" "mock-ca-key" "Cert" "mock-ca-cert" -}}
  {{- $cert := dict "Key" "mock-cert-key" "Cert" "mock-cert-cert" -}}
  {{- if not .Values.unittest }}
    {{- $existingCASecret := (lookup "v1" "Secret" .Values.namespace (include "bob-admission.caSecretName" .)) -}}
    {{- if and $existingCASecret $existingCASecret.data -}}
      {{- $_ := set $ca "Key" (index $existingCASecret.data "tls.key" | b64dec) -}}
      {{- $_ := set $ca "Cert" (index $existingCASecret.data "tls.crt" | b64dec) -}}
      {{- $existingCA := buildCustomCert ($ca.Cert | b64enc) ($ca.Key | b64enc) -}}
      {{- $generatedCert := genSignedCert $svcDomainName nil (list $svcDomainName) 3650 $existingCA -}}
      {{- $_ := set $cert "Key" $generatedCert.Key -}}
      {{- $_ := set $cert "Cert" $generatedCert.Cert -}}
    {{- else -}}
      {{- $generatedCA := genCA (printf "*.%s.svc" .Values.namespace) 3650 -}}
      {{- $generatedCert := genSignedCert $svcDomainName nil (list $svcDomainName) 3650 $generatedCA -}}
      {{- $_ := set $ca "Key" $generatedCA.Key -}}
      {{- $_ := set $ca "Cert" $generatedCA.Cert -}}
      {{- $_ := set $cert "Key" $generatedCert.Key -}}
      {{- $_ := set $cert "Cert" $generatedCert.Cert -}}
    {{- end -}}
  {{- end -}}
  {{- $_ := set .Values.global "_admissionCertData" (dict "ca" $ca "cert" $cert) -}}
{{- end -}}
{{- toYaml .Values.global._admissionCertData -}}
{{- end -}}
