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
    bool closing;
    [STAThread] static void Main() {
        Application.EnableVisualStyles();
        Application.Run(new Manager());
    }
    Manager() {
        Text = "Loom Home Node";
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
        foreach(string item in new[]{"i:Overview","p:Requests","u:Users","w:Loom Web","d:Donations","l:Upload limit","q:Stop"}) {
            string cmd=item.Substring(0,1);
            var b=new Button{Text=item.Substring(2),Width=88,Height=35,FlatStyle=FlatStyle.Flat,ForeColor=cmd=="q"?Color.Firebrick:state.ForeColor};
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
        if(mode=="menu"&&value=="q"&&!closing&&MessageBox.Show("Disconnect clients and stop the server?","Loom",MessageBoxButtons.YesNo)!=DialogResult.Yes)return;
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
        closing=false; state.Text="Loom    /    Starting"; SetMode("","Checking address and certificate…");
        string dir=AppDomain.CurrentDomain.BaseDirectory;
        var p=new Process();
        p.StartInfo=new ProcessStartInfo(Path.Combine(dir,"node.exe"),"--experimental-strip-types easy.mjs --window"){
            WorkingDirectory=dir,UseShellExecute=false,CreateNoWindow=true,RedirectStandardInput=true,
            RedirectStandardOutput=true,RedirectStandardError=true,StandardOutputEncoding=Encoding.UTF8,StandardErrorEncoding=Encoding.UTF8};
        p.OutputDataReceived+=(s,e)=>Receive(e.Data); p.ErrorDataReceived+=(s,e)=>Receive(e.Data);
        p.EnableRaisingEvents=true;
        p.Exited+=(s,e)=>{p.WaitForExit();BeginInvoke((Action)(()=>{
            state.Text="Loom    /    Stopped";SetMode("stopped","Review the output above or start the server again.");
            node=null;p.Dispose();if(closing)Close();
        }));};
        try{p.Start();node=p;p.BeginOutputReadLine();p.BeginErrorReadLine();}
        catch(Exception ex){Append(ex.Message);SetMode("stopped","Unable to start Node.");}
    }
}
