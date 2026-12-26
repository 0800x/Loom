// Issue a leaf certificate only. Never install a CA or modify system trust.
package main

import (
 "crypto/ecdsa"
 "crypto/elliptic"
 "crypto/rand"
 "crypto/x509"
 "crypto/x509/pkix"
 "encoding/pem"
 "fmt"
 "math/big"
 "net"
 "os"
 "time"
)

func issue(host string) error {
 ip := net.ParseIP(host)
 if ip == nil || ip.To4()==nil || ip.String()!=host || !ip.IsPrivate() && !ip.IsLoopback() {
  return fmt.Errorf("select a private IPv4 address")
 }
 key,err:=ecdsa.GenerateKey(elliptic.P256(),rand.Reader)
 if err!=nil{return err}
 serial,err:=rand.Int(rand.Reader,new(big.Int).Lsh(big.NewInt(1),126))
 if err!=nil{return err}
 serial.Add(serial,big.NewInt(1))
 now:=time.Now()
 leaf:=&x509.Certificate{
  SerialNumber:serial, Subject:pkix.Name{CommonName:"Loom Local HTTPS"},
  NotBefore:now.Add(-5*time.Minute),NotAfter:now.AddDate(1,0,0),
  BasicConstraintsValid:true,KeyUsage:x509.KeyUsageDigitalSignature,
  ExtKeyUsage:[]x509.ExtKeyUsage{x509.ExtKeyUsageServerAuth},IPAddresses:[]net.IP{ip},
 }
 der,err:=x509.CreateCertificate(rand.Reader,leaf,leaf,&key.PublicKey,key)
 if err!=nil{return err}
 priv,err:=x509.MarshalPKCS8PrivateKey(key)
 if err!=nil{return err}
 for _,item:=range []struct{name,kind string;data []byte}{
 {"private.pem","PRIVATE KEY",priv},{"Loom-public.pem","CERTIFICATE",der},
 }{
  f,e:=os.OpenFile(item.name,os.O_CREATE|os.O_EXCL|os.O_WRONLY,0600)
  if e!=nil{return e}
  e=pem.Encode(f,&pem.Block{Type:item.kind,Bytes:item.data})
  closeErr:=f.Close()
  if e!=nil{return e}
  if closeErr!=nil{return closeErr}
 }
 return nil
}
func main(){
 if len(os.Args)!=2{os.Exit(2)}
 if err:=issue(os.Args[1]);err!=nil{fmt.Fprintln(os.Stderr,err);os.Exit(1)}
}
