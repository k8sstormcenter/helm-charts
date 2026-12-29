{{- define "bob-daemon.clickhouse.env" -}}
{{- with .Values.clickhouse }}
{{- if .url }}
- name: CLICKHOUSE_URL
  value: {{ .url | quote }}
{{- with .user }}
- name: CLICKHOUSE_USER
  value: {{ . | quote }}
{{- end }}
{{- with .serverName }}
- name: CLICKHOUSE_SERVER_NAME
  value: {{ . | quote }}
{{- end }}
{{- with .database }}
- name: CLICKHOUSE_DATABASE
  value: {{ . | quote }}
{{- end }}
{{- end }}
{{- end }}
{{- end -}}

{{- define "bob-daemon.clickhouse.volumeMounts" -}}
{{- with .Values.clickhouse }}
{{- if and .url .secretName }}
- name: ch-client
  mountPath: /etc/ch-client
  readOnly: true
{{- end }}
{{- end }}
{{- end -}}

{{- define "bob-daemon.clickhouse.volumes" -}}
{{- with .Values.clickhouse }}
{{- if and .url .secretName }}
- name: ch-client
  secret:
    secretName: {{ .secretName | quote }}
    optional: true
{{- end }}
{{- end }}
{{- end -}}
