using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;
using System.Text.Json;

namespace EvolyraLifeDiary;
internal static class Program {
    [STAThread] static void Main() {
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        Application.Run(new DiaryWindow());
    }
}
sealed class DiaryWindow : Form {
    const string Origin = "https://evolyra.local";
    readonly WebView2 view = new() { Dock = DockStyle.Fill };
    readonly bool smoke = Environment.GetCommandLineArgs().Contains("--smoke-test");
    public DiaryWindow() {
        Text = "Evolyra Life";
        Width=1280; Height=850; MinimumSize=new Size(380,500);
        Icon=System.Drawing.Icon.ExtractAssociatedIcon(Application.ExecutablePath);
        BackColor=Color.FromArgb(228,233,223);
        Controls.Add(view);
        Shown += async (_,_)=>await Open();
    }
    static bool Local(string url) => Uri.TryCreate(url,UriKind.Absolute,out var u)&&u.Scheme=="https"&&u.Host=="evolyra.local"&&u.Port==443;
    async Task Open() {
        try {
            string data = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"Shreeji Tech Ventures","Evolyra Life Diary","WebView2");
            var env = await CoreWebView2Environment.CreateAsync(null,data);
            await view.EnsureCoreWebView2Async(env);
            var core=view.CoreWebView2;
            core.SetVirtualHostNameToFolderMapping("evolyra.local",Path.Combine(AppContext.BaseDirectory,"www"),CoreWebView2HostResourceAccessKind.Deny);
            core.Settings.AreHostObjectsAllowed=false;
            core.Settings.AreDevToolsEnabled=false;
            core.Settings.AreDefaultContextMenusEnabled=false;
            core.Settings.IsStatusBarEnabled=false;
            core.NavigationStarting += (_,e)=>{if(!Local(e.Uri))e.Cancel=true;};
            core.NewWindowRequested += (_,e)=>e.Handled=true;
            core.PermissionRequested += (_,e)=>e.State=CoreWebView2PermissionState.Deny;
            core.AddWebResourceRequestedFilter("*",CoreWebView2WebResourceContext.All);
            core.WebResourceRequested += (_,e)=>{
                if(!Local(e.Request.Uri)&&!e.Request.Uri.StartsWith("blob:https://evolyra.local/",StringComparison.Ordinal)&&!e.Request.Uri.StartsWith("data:",StringComparison.Ordinal))e.Response=env.CreateWebResourceResponse(null,403,"Forbidden","");
            };
            core.WebMessageReceived += async (_,e)=>{
                if(!Local(e.Source))return;
                try{
                    using var message=JsonDocument.Parse(e.WebMessageAsJson);
                    var root=message.RootElement;var type=root.GetProperty("type").GetString();
                    if(type=="print")core.ShowPrintUI(CoreWebView2PrintDialogKind.Browser);
                    else if(type=="cloudRequest"||type=="googleAuth"){
                        var response=type=="googleAuth"?await GoogleDesktopAuth.Authorize(root):await CloudTransport.Request(root);
                        if(Local(core.Source))core.PostWebMessageAsJson(JsonSerializer.Serialize(response));
                    }else if(type=="openCloudLogin")CloudTransport.OpenLogin(root.GetProperty("url").GetString());
                }catch(Exception ex) when (ex is JsonException || ex is KeyNotFoundException || ex is InvalidOperationException || ex is System.ComponentModel.Win32Exception){}
            };
            core.DownloadStarting += (_,e)=>{
                string name=Path.GetFileName(e.ResultFilePath);
                if(!name.StartsWith("Evolyra",StringComparison.Ordinal)||!(name.EndsWith(".evdiary",StringComparison.OrdinalIgnoreCase)||name.EndsWith(".png",StringComparison.OrdinalIgnoreCase))){e.Cancel=true;return;}
                using var dialog=new SaveFileDialog { FileName=name, Filter=name.EndsWith(".png")?"PNG image|*.png":"Evolyra encrypted diary|*.evdiary", OverwritePrompt=true };
                e.Handled=true;
                if(dialog.ShowDialog(this)==DialogResult.OK)e.ResultFilePath=dialog.FileName;
                else e.Cancel=true;
            };
            if(smoke)core.NavigationCompleted += async (_,e)=>{
                if(!e.IsSuccess){Environment.ExitCode=2;Close();return;}
                for(int i=0;i<30;i++){
                    string result=await core.ExecuteScriptAsync("document.querySelector('[data-a=\"welcomeGuest\"]')?.click(); document.querySelectorAll('.nav .tab').length");
                    if(result=="15"){File.WriteAllText(Path.Combine(Path.GetTempPath(),"evolyra-diary-smoke.txt"),"15 diary tabs loaded");Close();return;}
                    await Task.Delay(300);
                }
                Environment.ExitCode=3;Close();
            };
            core.Navigate(Origin+"/index.html");
        } catch(Exception ex) {
            if(smoke){Environment.ExitCode=1;File.WriteAllText(Path.Combine(Path.GetTempPath(),"evolyra-diary-smoke-error.txt"),ex.ToString());Close();return;}
            MessageBox.Show("Evolyra Life needs the Microsoft Edge WebView2 Runtime. Install or repair WebView2 and restart the app. Your diary has not been changed.","Evolyra Life",MessageBoxButtons.OK,MessageBoxIcon.Information);
            Close();
        }
    }
}
