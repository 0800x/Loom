using System;
using System.IO;
using System.Diagnostics;
using System.Drawing;
using System.Windows.Forms;
using System.Text;
using System.Collections.Generic;

class Manager : Form {
    readonly Label state = new Label(), prompt = new Label();
    readonly TextBox entry = new TextBox(), log = new TextBox();
    readonly Button submit = new Button(), start = new Button();
    readonly List<Button> actions = new List<Button>();
    Process node;
    string mode = "";
    bool closing, restarting, renew;
    static readonly string Bundle = AppDomain.CurrentDomain.BaseDirectory;
    static readonly bool Portable = File.Exists(Path.Combine(Bundle,"PORTABLE.txt"));
    static readonly string Data = Path.Combine(Portable ? Bundle :
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"LoomNodeData");
    static ProcessStartInfo NodeCommand(string options) {
        return new ProcessStartInfo(Path.Combine(Bundle,"node.exe"),"--experimental-strip-types easy.mjs "+options) {
            WorkingDirectory=Bundle, UseShellExecute=false, CreateNoWindow=true
        };
    }
    [STAThread] static int Main(string[] args) {
        if(args.Length==1 && args[0]=="--self-test") {
            using(var child=Process.Start(NodeCommand("--self-test"))) {
                child.WaitForExit();
                return child.ExitCode;
            }
        }
        Application.EnableVisualStyles();
        // Both shortcuts and the portable executable must serialize access to
        // their own store, including the first certificate generation.
        string key;
        using(var hash=System.Security.Cryptography.SHA256.Create()) {
            key=BitConverter.ToString(hash.ComputeHash(Encoding.UTF8.GetBytes(Data.ToUpperInvariant())));
        }
        bool first;
        using(var gate=new System.Threading.Mutex(true,"Local\\LoomNode-"+key,out first)) {
            if(!first) {
                MessageBox.Show("Loom Manager is already open for this Node. Close that window before renewing a certificate.","Loom Home Node");
                return 0;
            }
            Application.Run(new Manager(args.Length==1 && args[0]=="--renew"));
        }
        return 0;
    }
    Manager(bool renewCertificate) {
        renew=renewCertificate;
        Text = Portable ? "Loom Home Node  ·  Portable" : "Loom Home Node";
        Font = new Font("Segoe UI", 10);
        BackColor = Color.FromArgb(242,246,250);
        MinimumSize = new Size(730,480);
        ClientSize = new Size(860,570);
        StartPosition = FormStartPosition.CenterScreen;
        var grid = new TableLayoutPanel { Dock=DockStyle.Fill, Padding=new Padding(20), ColumnCount=1, RowCount=5 };
        Controls.Add(grid);
        foreach (int h in new int[]{52,52,0,44,44})
            grid.RowStyles.Add(h==0 ? new RowStyle(SizeType.Percent,100) : new RowStyle(SizeType.Absolute,h));
        state.Font=new Font(Font.FontFamily,16,FontStyle.Bold);
        state.ForeColor=Color.FromArgb(13,88,106);
        grid.Controls.Add(state); state.Dock=DockStyle.Fill;
        var bar=new FlowLayoutPanel {Dock=DockStyle.Fill, AutoScroll=true, WrapContents=false};
        grid.Controls.Add(bar);
        start.Text="Start"; start.Click+=(s,e)=>Launch(); start.Height=35; bar.Controls.Add(start);
        foreach(string item in new[]{"i:Overview","p:Requests","u:Users","w:Loom Web","d:Donations","l:Upload limit","r:Restart","q:Stop"}) {
            string cmd=item.Substring(0,1);
            var b=new Button{Text=item.Substring(2),Width=84,Height=35,FlatStyle=FlatStyle.Flat,ForeColor=cmd=="q"?Color.Firebrick:state.ForeColor};
            b.Click+=(s,e)=>Send(cmd);actions.Add(b);bar.Controls.Add(b);
        }
        log.Multiline=true;log.ReadOnly=true;log.ScrollBars=ScrollBars.Both;log.WordWrap=false;
        log.Font=new Font("Consolas",10);log.BackColor=Color.FromArgb(21,34,48);log.ForeColor=Color.WhiteSmoke;
        grid.Controls.Add(log);log.Dock=DockStyle.Fill;
        grid.Controls.Add(prompt);prompt.Dock=DockStyle.Fill;prompt.TextAlign=ContentAlignment.MiddleLeft;
        var input=new Panel{Dock=DockStyle.Fill};grid.Controls.Add(input);
        input.Controls.Add(entry);entry.Dock=DockStyle.Fill;input.Controls.Add(submit);
        submit.Dock=DockStyle.Right;submit.Width=108;submit.Text="Continue";submit.Click+=(s,e)=>Send(entry.Text);
        AcceptButton=submit;
        Shown+=(s,e)=>Launch();
        FormClosing+=(s,e)=>{
            if(node==null)return;
            e.Cancel=true;
            if(mode=="menu"){closing=true;Send("q");}
            else if(mode=="address"){closing=true;node.StandardInput.Close();}
            else prompt.Text="Complete or cancel the current step before closing.";
        };
    }
    void SetMode(string value,string label) {
        mode=value;prompt.Text=label;
        start.Enabled=value=="stopped";
        foreach(var b in actions)b.Enabled=value=="menu";
        entry.Enabled=submit.Enabled=value=="address"||value=="input";
        if(entry.Enabled)entry.Focus();
    }
    void Send(string value) {
        if(node==null||node.HasExited||mode=="")return;
        if(mode=="menu" && (value=="q" || value=="r") && !closing) {
            bool restart=value=="r";
            if(MessageBox.Show(restart ? "Disconnect clients and restart the server?" :
                  "Disconnect clients and stop the server?","Loom",MessageBoxButtons.YesNo)!=DialogResult.Yes)return;
            restarting=restart;
            value="q";
        }
        SetMode("","Working…");entry.Clear();
        try { node.StandardInput.WriteLine(value); } catch(IOException){Append("Server input closed.");}
    }
    void Append(string line){
        if(log.TextLength>120000)log.Clear();
        log.AppendText(line+Environment.NewLine);
    }
    void Receive(string line) {
        if(line==null||IsDisposed)return;
        BeginInvoke((Action)(()=>{
            if(line.StartsWith("@loom:")) {
                string[] parts=line.Split(new[]{':'},3);
                if(parts.Length==3) {
                    if(parts[1]=="menu")state.Text="Loom    /    Online   ·   Private LAN";
                    SetMode(parts[1],parts[2]);
                }
            } else Append(line);
        }));
    }
    void Launch(){
        if(node!=null)return;
        closing=false; restarting=false; state.Text="Loom    /    Starting"; SetMode("","Checking address and certificate…");
        foreach(var file in new[]{"node.exe","easy.mjs","issue.exe","src/bootstrap/server.ts","web/dist/index.html","node_modules/ws/package.json"}) {
            if(File.Exists(Path.Combine(Bundle,file)))continue;
            state.Text="Loom    /    Incomplete bundle";
            SetMode("stopped","Restore the full package. Missing "+file);
            return;
        }
        var p=new Process();
        p.StartInfo=NodeCommand(renew ? "--window --renew" : "--window");
        p.StartInfo.RedirectStandardInput=true;
        p.StartInfo.RedirectStandardOutput=true;
        p.StartInfo.RedirectStandardError=true;
        p.StartInfo.StandardOutputEncoding=Encoding.UTF8;
        p.StartInfo.StandardErrorEncoding=Encoding.UTF8;
        p.OutputDataReceived+=(s,e)=>Receive(e.Data); p.ErrorDataReceived+=(s,e)=>Receive(e.Data);
        p.EnableRaisingEvents=true;
        p.Exited+=(s,e)=>{p.WaitForExit();BeginInvoke((Action)(()=>{
            state.Text="Loom    /    Stopped";SetMode("stopped","Review the output above or start the server again.");
            bool relaunch=restarting && p.ExitCode==0;
            node=null;p.Dispose();
            if(closing)Close();
            else if(relaunch)Launch();
        }));};
        try{p.Start();renew=false;node=p;p.BeginOutputReadLine();p.BeginErrorReadLine();}
        catch(Exception ex){Append(ex.Message);SetMode("stopped","Unable to start Node.");}
    }
}
