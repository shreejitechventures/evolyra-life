using System.Net.Http;
using System.Text;
using System.Text.Json;
using System.Diagnostics;
namespace EvolyraLifeDiary;

internal static class CloudTransport
{
    private static readonly HttpClient Client = new(new HttpClientHandler { AllowAutoRedirect = false, UseCookies = false }) { Timeout = TimeSpan.FromSeconds(85) };
    private const int Limit = 17000000;
    private static bool DownloadHost(string host) => host == "onedrive.live.com" || host == "api.onedrive.com" ||
        new[] {"1drv.com","onedrive.com","storage.live.com","sharepoint.com"}.Any(d=>host==d||host.EndsWith("."+d,StringComparison.Ordinal));
    private static bool Valid(Uri? uri,string method,bool auth)
    {
        if(uri is null||!uri.IsAbsoluteUri||uri.Scheme!="https"||uri.Port!=443||uri.UserInfo!=""||uri.Fragment!="")return false;
        var host=uri.Host;var path=uri.AbsolutePath;
        if(host=="oauth2.googleapis.com")return !auth&&method=="POST"&&path=="/token";
        if(host=="openidconnect.googleapis.com")return auth&&method=="GET"&&path=="/v1/userinfo";
        if(host=="www.googleapis.com")return auth&&(method=="GET"&&(path=="/drive/v3/files"||path.StartsWith("/drive/v3/files/",StringComparison.Ordinal))||(method=="POST"||method=="PUT")&&path=="/upload/drive/v3/files");
        if(host=="login.microsoftonline.com")return !auth&&method=="POST"&&(path=="/consumers/oauth2/v2.0/token"||path=="/consumers/oauth2/v2.0/devicecode");
        if(host=="graph.microsoft.com")return auth&&(method=="GET"&&(path=="/v1.0/me"||path.StartsWith("/v1.0/me/drive/",StringComparison.Ordinal))||
            method=="PUT"&&path.StartsWith("/v1.0/me/drive/items/",StringComparison.Ordinal)&&path.EndsWith(":/content",StringComparison.Ordinal));
        return !auth&&method=="GET"&&DownloadHost(host);
    }
    public static async Task<object> Request(JsonElement r)
    {
        string id="";
        try
        {
            id=r.GetProperty("id").GetString()??"";
            var method=r.GetProperty("method").GetString()??"";
            var body=r.GetProperty("body").GetString()??"";
            var headers=r.GetProperty("headers");
            if(id.Length>12||id.Any(c=>!char.IsAsciiDigit(c))||body.Length>Limit||
                !Uri.TryCreate(r.GetProperty("url").GetString(),UriKind.Absolute,out var uri)||!Valid(uri,method,headers.TryGetProperty("Authorization",out _)))throw new InvalidOperationException();
            using var req=new HttpRequestMessage(new HttpMethod(method),uri);
            if(method!="GET")req.Content=new ByteArrayContent(Encoding.UTF8.GetBytes(body));
            foreach(var header in headers.EnumerateObject())
            {
                string value=header.Value.GetString()??"";
                if(header.Name=="Content-Type"&&req.Content!=null)req.Content.Headers.ContentType=System.Net.Http.Headers.MediaTypeHeaderValue.Parse(value);
                else if(header.Name=="Content-Range"&&req.Content!=null)req.Content.Headers.Add(header.Name,value);
                else if(header.Name=="Authorization"||header.Name=="If-None-Match"||header.Name=="X-Upload-Content-Type"||header.Name=="X-Upload-Content-Length")req.Headers.Add(header.Name,value);
                else throw new InvalidOperationException();
            }
            using var resp=await Client.SendAsync(req,HttpCompletionOption.ResponseHeadersRead);
            if(resp.Content.Headers.ContentLength>Limit)throw new InvalidOperationException();
            await using var stream=await resp.Content.ReadAsStreamAsync();
            using var target=new MemoryStream();byte[] chunk=new byte[8192];int n;
            while((n=await stream.ReadAsync(chunk))>0){if(target.Length+n>Limit)throw new InvalidOperationException();target.Write(chunk,0,n);}
            return new {type="cloudResponse",id,status=(int)resp.StatusCode,body=Encoding.UTF8.GetString(target.ToArray()),location=resp.Headers.Location?.ToString()??""};
        }
        catch{return new {type="cloudResponse",id,error=true};}
    }
    public static void OpenLogin(string? url)
    {
        if(!Uri.TryCreate(url,UriKind.Absolute,out var u)||u.Scheme!="https"||u.Port!=443||u.UserInfo!="")return;
        if(((u.Host=="microsoft.com"||u.Host=="www.microsoft.com")&&u.AbsolutePath=="/devicelogin")||(u.Host=="login.microsoftonline.com"&&u.AbsolutePath=="/common/oauth2/deviceauth"))
            Process.Start(new ProcessStartInfo(u.AbsoluteUri){UseShellExecute=true});
    }
}
