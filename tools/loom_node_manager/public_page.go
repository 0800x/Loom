package main

import (
 "fmt"
 "net/url"
 "strconv"
 "strings"
)

func configuredUploadLimit(values map[string]string) string {
 raw := values["LOOM_MAX_ATTACHMENT_BYTES"]
 if raw == "" { raw = "104857600" }
 if validateRuntimeSetting("LOOM_MAX_ATTACHMENT_BYTES", raw) != nil { return "Invalid setting — check production .env" }
 n, _ := strconv.ParseInt(raw, 10, 64)
 return fmt.Sprintf("%.1f MiB encrypted / %.1f MiB media before encryption", float64(n)/(1024*1024), float64(n-28)/(1024*1024))
}

func publicNodeURL(raw string) string {
 u, err := url.Parse(strings.TrimSpace(raw))
 if err != nil || u.Scheme != "https" || u.Host == "" || u.User != nil { return "" }
 u.Path, u.RawPath, u.RawQuery, u.Fragment = "", "", "", ""
 return strings.TrimRight(u.String(), "/")
}

func (m model) publicPageView() string {
 values := loadEnv(m.mgr.envPath)
 var b strings.Builder
 b.WriteString(titleStyle.Render("Public node page") + "\n\n")
 base := publicNodeURL(values["LOOM_PUBLIC_BASE_URL"])
 if d := m.snapshot.Diagnostics; d != nil {
  base = publicNodeURL(d.Network.PublicBaseURL)
  b.WriteString(fact("Running Node", d.Node.ServerVersion))
  b.WriteString(fact("Federation", d.Federation.Mode))
  b.WriteString(fact("Registered users", metric(d.Storage.Database.Stats, "accounts")))
  b.WriteString(fact("Process uptime", fmt.Sprintf("%d seconds", d.Runtime.UptimeSeconds)))
 }
 if base != "" {
  b.WriteString(fact("Public page", base + "/"))
  b.WriteString(fact("Share / download QR", base + "/node-qr.svg"))
  b.WriteString(fact("Public status JSON", base + "/api/v1/server/status"))
 } else { b.WriteString(fact("Public URL", "Unavailable — refresh diagnostics")) }
 b.WriteString("\n" + titleStyle.Render("Production configuration") + "\n")
 web:=values["LOOM_WEB_ENABLED"]=="true"
 b.WriteString(fact("Loom Web",status(web,"Enabled","Disabled")))
 if web && base!="" { b.WriteString(fact("Browser URL",base+"/web/")) }
 b.WriteString(fact("Donations",status(values["LOOM_SHOW_PROJECT_SUPPORT"]=="true","Visible","Hidden")))
 b.WriteString(fact("Configured upload limit", configuredUploadLimit(values)))
 b.WriteString(fact("Public process memory", status(values["LOOM_PUBLIC_RESOURCE_METRICS"] == "true", "Shown: process RSS and heap", "Hidden (default)")))
 b.WriteString("\nChanges recreate only the Node and briefly interrupt connections.\nThe proxy can enforce a lower upload ceiling; Nginx/Caddy configuration is separate.\nConfiguration values are from .env; they are not a runtime attestation.\n\nProject overview, clients and optional project donations appear on the public page.\nProject: https://github.com/0800x/Loom\n")
 return b.String()
}

func (m model) publicPageActions() []action {
 values := loadEnv(m.mgr.envPath)
 current := values["LOOM_PUBLIC_RESOURCE_METRICS"]
 if current == "" { current = "false" }
 return []action{
  {label:"Refresh", hint:"reload Node diagnostics and page configuration", kind:"refresh"},
  toggleSetting("Web client · /web/","LOOM_WEB_ENABLED",values["LOOM_WEB_ENABLED"]),
  toggleSetting("Donations","LOOM_SHOW_PROJECT_SUPPORT",values["LOOM_SHOW_PROJECT_SUPPORT"]),
  nodeRestart(),
  toggleSetting("Public process metrics","LOOM_PUBLIC_RESOURCE_METRICS",current),
 }
}

func toggleSetting(name,key,current string) action {
 enabled := current=="true"
 label, next := "[ OFF ]  "+name, "true"
 if enabled { label, next = "[ ON  ]  "+name, "false" }
 return settingAction(label, "Switch to "+next+" · restarts the Node after confirmation", key,next,current,true)
}

func (m model) storageActions() []action {
 values:=loadEnv(m.mgr.envPath)
 limit:=values["LOOM_MAX_ATTACHMENT_BYTES"]
 if limit=="" { limit="104857600" }
 actions:=[]action{{label:"Verify storage",hint:"refresh MinIO/S3 health and bucket probe",kind:"refresh"}}
 for _, mib := range []int64{10,25,50,100,250,500,1024,2048} {
  size:=strconv.FormatInt(mib*1024*1024,10)
  label:=fmt.Sprintf("  %d MiB",mib)
  if limit==size {label="●"+label}
  actions=append(actions,settingAction(label,"Per encrypted upload · check proxy limit · restarts Node","LOOM_MAX_ATTACHMENT_BYTES",size,limit,true))
 }
 return append(actions,action{label:"Restart MinIO",hint:"restart object storage service",kind:"compose",args:[]string{"restart","minio"},dangerous:true})
}

func nodeRestart() action {
 return action{label:"Restart Node",hint:"Reload .env and recreate only loom-node. Connected clients briefly disconnect.",kind:"compose",args:[]string{"up","-d","--no-deps","--pull","never","--force-recreate","--wait","--wait-timeout","130","loom-node"},dangerous:true}
}
