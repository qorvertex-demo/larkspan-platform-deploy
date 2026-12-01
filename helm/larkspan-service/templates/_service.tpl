{{/*
One Larkspan service: a Deployment and its ClusterIP Service, named after the
chart. A service chart's templates/all.yaml is just
  {{ include "larkspan-service.all" . }}
and its values.yaml says the rest: image, ports, env, secretEnv, resources.
*/}}
{{- define "larkspan-service.name" -}}
{{- .Chart.Name -}}
{{- end -}}

{{- define "larkspan-service.labels" -}}
app.kubernetes.io/name: {{ include "larkspan-service.name" . }}
app.kubernetes.io/part-of: larkspan
app.kubernetes.io/version: {{ .Values.image.tag | default .Chart.AppVersion | quote }}
{{- end -}}

{{- define "larkspan-service.all" -}}
apiVersion: apps/v1
kind: Deployment
metadata:
  name: {{ include "larkspan-service.name" . }}
  labels:
    {{- include "larkspan-service.labels" . | nindent 4 }}
spec:
  replicas: {{ .Values.replicas | default 2 }}
  selector:
    matchLabels:
      app.kubernetes.io/name: {{ include "larkspan-service.name" . }}
  template:
    metadata:
      labels:
        {{- include "larkspan-service.labels" . | nindent 8 }}
    spec:
      containers:
        - name: {{ include "larkspan-service.name" . }}
          image: "{{ .Values.image.repository }}:{{ .Values.image.tag | default .Chart.AppVersion }}"
          ports:
            {{- range .Values.ports }}
            - name: {{ .name }}
              containerPort: {{ .port }}
            {{- end }}
          env:
            {{- range .Values.env }}
            - name: {{ .name }}
              value: {{ .value | quote }}
            {{- end }}
            {{- range $name, $key := .Values.secretEnv }}
            - name: {{ $name }}
              valueFrom:
                secretKeyRef:
                  name: {{ include "larkspan-service.name" $ }}
                  key: {{ $key }}
            {{- end }}
          {{- with .Values.probePath }}
          readinessProbe:
            httpGet:
              path: {{ . }}
              port: {{ (index $.Values.ports 0).name }}
          {{- end }}
          resources:
            {{- toYaml .Values.resources | nindent 12 }}
---
apiVersion: v1
kind: Service
metadata:
  name: {{ include "larkspan-service.name" . }}
  labels:
    {{- include "larkspan-service.labels" . | nindent 4 }}
spec:
  selector:
    app.kubernetes.io/name: {{ include "larkspan-service.name" . }}
  ports:
    {{- range .Values.ports }}
    - name: {{ .name }}
      port: {{ .port }}
      targetPort: {{ .name }}
    {{- end }}
{{- end -}}
