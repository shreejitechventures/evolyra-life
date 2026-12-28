using System.Diagnostics;
using System.Net;
using System.Net.Http;
using System.Net.Sockets;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;

namespace EvolyraLifeDiary;

internal static class GoogleDesktopAuth
{
    private static readonly SemaphoreSlim Gate=new(1,1);
    private static readonly HttpClient Client=new(new HttpClientHandler{AllowAutoRedirect=false,UseCookies=false}){Timeout=TimeSpan.FromSeconds(40)};
    private const string Scope="openid https://www.googleapis.com/auth/userinfo.email https://www.googleapis.com/auth/drive.appdata";
    private static string RandomToken()=>Convert.ToHexString(RandomNumberGenerator.GetBytes(32)).ToLowerInvariant();
    private static string Enc(string s)=>Uri.EscapeDataString(s);
    private static string Query(Dictionary<string,string> values)=>string.Join("&",values.Select(p=>Enc(p.Key)+"="+Enc(p.Value)));
    private static Dictionary<string,string> Parse(string query)
    {
        var result=new Dictionary<string,string>(StringComparer.Ordinal);
        foreach(string field in query.TrimStart('?').Split('&',StringSplitOptions.RemoveEmptyEntries))
        {
            var pair=field.Split('=',2);string key=Uri.UnescapeDataString(pair[0]),value=pair.Length>1?Uri.UnescapeDataString(pair[1].Replace("+"," ")):"";
            if(!result.TryAdd(key,value))throw new InvalidOperationException();
        }
        return result;
    }
    private static async Task Reply(NetworkStream stream,bool ok,CancellationToken ct)
    {
        string body=ok?"Google sign-in received. Return to Evolyra Life.":"This was not a valid Evolyra Life sign-in request.";
        byte[] b=Encoding.UTF8.GetBytes(body),h=Encoding.ASCII.GetBytes($"HTTP/1.1 {(ok?"200 OK":"400 Bad Request")}\r\nContent-Type: text/plain; charset=utf-8\r\nCache-Control: no-store\r\nReferrer-Policy: no-referrer\r\nContent-Length: {b.Length}\r\nConnection: close\r\n\r\n");
        await stream.WriteAsync(h,ct);await stream.WriteAsync(b,ct);
    }
    public static async Task<object> Authorize(JsonElement r)
    {
        string id=r.GetProperty("id").GetString()??"",client=r.GetProperty("client").GetString()??"";
        if(!Regex.IsMatch(id,"^[0-9]{1,12}$")||!Regex.IsMatch(client,@"^[A-Za-z0-9_-]+\.apps\.googleusercontent\.com$")||!await Gate.WaitAsync(0))return new {type="cloudResponse",id,error=true};
        TcpListener? server=null;
        try
        {
            using var timeout=new CancellationTokenSource(TimeSpan.FromMinutes(5));var ct=timeout.Token;
            server=new TcpListener(IPAddress.Loopback,0);server.Start();
            int port=((IPEndPoint)server.LocalEndpoint).Port;string redirect=$"http://127.0.0.1:{port}/oauth2callback";
            string state=RandomToken(),verifier=RandomToken();
            string challenge=Convert.ToBase64String(SHA256.HashData(Encoding.ASCII.GetBytes(verifier))).TrimEnd('=').Replace('+','-').Replace('/','_');
            var parameters=new Dictionary<string,string>{
                {"client_id",client},{"redirect_uri",redirect},{"response_type","code"},{"scope",Scope},{"state",state},
                {"code_challenge",challenge},{"code_challenge_method","S256"},{"access_type","offline"},{"prompt","select_account consent"}
            };
            Process.Start(new ProcessStartInfo("https://accounts.google.com/o/oauth2/v2/auth?"+Query(parameters)){UseShellExecute=true});
            string? code=null;
            for(int tries=0;tries<10&&code==null;tries++)
            {
                using var socket=await server.AcceptTcpClientAsync(ct);
                using var stream=socket.GetStream();using var readTimeout=CancellationTokenSource.CreateLinkedTokenSource(ct);readTimeout.CancelAfter(TimeSpan.FromSeconds(5));
                try{
                    var buffer=new byte[16384];int size=0;string header="";
                    while(size<buffer.Length&&!header.Contains("\r\n\r\n")){
                        int n=await stream.ReadAsync(buffer.AsMemory(size),readTimeout.Token);if(n==0)break;size+=n;header=Encoding.ASCII.GetString(buffer,0,size);
                    }
                    var lines=header.Split("\r\n");var first=lines[0].Split(' ');
                    bool host=lines.Any(line=>line.Equals($"Host: 127.0.0.1:{port}",StringComparison.OrdinalIgnoreCase));
                    if(!host||first.Length<3||first[0]!="GET"||!first[1].StartsWith("/oauth2callback?",StringComparison.Ordinal)){
                        await Reply(stream,false,ct);continue;
                    }
                    var q=Parse(first[1].Substring(first[1].IndexOf('?')+1));
                    if(!q.TryGetValue("state",out var returned)||!CryptographicOperations.FixedTimeEquals(Encoding.UTF8.GetBytes(returned),Encoding.UTF8.GetBytes(state))||!q.TryGetValue("code",out code)||string.IsNullOrEmpty(code)){
                        code=null;await Reply(stream,false,ct);continue;
                    }
                    await Reply(stream,true,ct);
                }catch(OperationCanceledException)when(!ct.IsCancellationRequested){continue;}
            }
            if(code==null)throw new InvalidOperationException();
            server.Stop();server=null;
            using var form=new FormUrlEncodedContent(new Dictionary<string,string>{{"client_id",client},{"code",code},{"code_verifier",verifier},{"redirect_uri",redirect},{"grant_type","authorization_code"}});
            using var response=await Client.PostAsync("https://oauth2.googleapis.com/token",form,ct);
            string body=await response.Content.ReadAsStringAsync(ct);
            if(!response.IsSuccessStatusCode||body.Length>100000)throw new InvalidOperationException();
            return new {type="cloudResponse",id,status=200,body};
        }
        catch{return new {type="cloudResponse",id,error=true};}
        finally{server?.Stop();Gate.Release();}
    }
}
