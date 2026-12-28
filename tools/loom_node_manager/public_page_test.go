package main

import (
 "strings"
 "testing"
)

func TestPublicPageSettings(t *testing.T) {
 for _, value := range []string{"29","104857600","2147483648"} {
  if err := validateRuntimeSetting("LOOM_MAX_ATTACHMENT_BYTES",value); err != nil { t.Fatalf("valid limit %s: %v",value,err) }
 }
 for _, value := range []string{"28","2147483649","-1","1e8","100\nEVIL=true","0100"} {
  if validateRuntimeSetting("LOOM_MAX_ATTACHMENT_BYTES",value) == nil { t.Fatalf("accepted invalid limit %q",value) }
 }
 if validateRuntimeSetting("LOOM_PUBLIC_RESOURCE_METRICS","true") != nil { t.Fatal("metrics opt-in rejected") }
 if validateRuntimeSetting("LOOM_ADMIN_TOKEN","anything") == nil { t.Fatal("unexpected setting allowed") }
 if !strings.Contains(configuredUploadLimit(map[string]string{}),"100.0 MiB") { t.Fatal("default ceiling incorrect") }
}

func TestPublicNodeURL(t *testing.T) {
 if got := publicNodeURL("https://node.example:8443/path?token=hidden#fragment"); got != "https://node.example:8443" { t.Fatal(got) }
 for _, raw := range []string{"javascript:alert(1)","http://node.example","https://user:secret@node.example"} {
  if publicNodeURL(raw) != "" { t.Fatalf("unsafe URL accepted: %s",raw) }
 }
}

func TestToggleRequiresConfirmationAndInvertsState(t *testing.T) {
 for current, next := range map[string]string{"true":"false","false":"true"} {
  a:=toggleSetting("Video","LOOM_VIDEO_CALLS_ENABLED",current)
  if !a.dangerous || a.disabled || a.args[1]!=next { t.Fatal(a) }
 }
}

func TestWebSettingsAndIsolatedRestart(t *testing.T) {
 for _,key:= range []string{"LOOM_WEB_ENABLED","LOOM_SHOW_PROJECT_SUPPORT"} {
  if validateRuntimeSetting(key,"true")!=nil || validateRuntimeSetting(key,"false")!=nil || validateRuntimeSetting(key,"1")==nil { t.Fatal(key) }
  a:=toggleSetting("web",key,"")
  if !a.dangerous || a.disabled || a.args[1]!="true" {t.Fatal(a)}
 }
 a:=nodeRestart()
 if !a.dangerous || !strings.Contains(strings.Join(a.args," "),"--no-deps --pull never --force-recreate") {t.Fatal(a)}
}
