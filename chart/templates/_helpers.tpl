{{- define "banking-demo.fullname" -}}
{{- .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "banking-demo.labels" -}}
app.kubernetes.io/name: banking-demo
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end -}}

{{- define "banking-demo.selectorLabels" -}}
app.kubernetes.io/name: banking-demo
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}
