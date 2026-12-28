package com.shreejitechventures.evolyralife.diary;

import android.app.Activity;
import android.content.Intent;
import android.graphics.Color;
import android.net.Uri;
import android.os.Bundle;
import android.print.PrintManager;
import android.util.Base64;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowInsets;
import android.webkit.*;
import android.widget.FrameLayout;
import android.widget.Toast;
import java.io.*;
import java.util.*;
import java.net.*;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.*;
import org.json.*;
import com.google.android.gms.auth.api.identity.Identity;
import com.google.android.gms.auth.api.identity.AuthorizationRequest;
import com.google.android.gms.auth.api.identity.AuthorizationResult;
import com.google.android.gms.common.api.Scope;

public class MainActivity extends Activity {
    private static final String HOST = "appassets.androidplatform.net";
    private static final String ORIGIN = "https://" + HOST;
    private static final int PICK = 10, SAVE = 11, GOOGLE_AUTH = 12;
    private static final Set<String> ASSETS = new HashSet<>(Arrays.asList("index.html","app.js","art.js","diary.js","ink.js","storage.js","welcome.js","cloud-config.js","cloud-core.js","cloud-provider.js","cloud-google.js","cloud.js","welcome.css","style.css","diary.css","logo.png","icon-192.png","icon-512.png","OpenSans-Regular.ttf","OpenSans-Semibold.ttf","OpenSans-Bold.ttf","manifest.webmanifest","sw.js"));
    private final ExecutorService cloudExecutor=Executors.newFixedThreadPool(2);
    private WebView web;
    private static boolean downloadHost(String host) {
        return host.equals("onedrive.live.com")||host.equals("api.onedrive.com")||
          host.matches("(?:[a-z0-9-]+\\.)*(?:1drv\\.com|onedrive\\.com|storage\\.live\\.com|sharepoint\\.com)");
    }
    private static boolean validCloudUrl(URI u,String method,boolean authorization) {
        if(!"https".equalsIgnoreCase(u.getScheme())||u.getHost()==null||u.getUserInfo()!=null||u.getFragment()!=null||(u.getPort()!=-1&&u.getPort()!=443))return false;
        String host=u.getHost().toLowerCase(Locale.ROOT),path=u.getPath();
        if(host.equals("openidconnect.googleapis.com"))return authorization&&method.equals("GET")&&path.equals("/v1/userinfo");
        if(host.equals("www.googleapis.com"))return authorization&&(
            method.equals("GET")&&(path.equals("/drive/v3/files")||path.startsWith("/drive/v3/files/"))||
            (method.equals("POST")||method.equals("PUT"))&&path.equals("/upload/drive/v3/files"));
        if(host.equals("login.microsoftonline.com"))return !authorization&&method.equals("POST")&&
          (path.equals("/consumers/oauth2/v2.0/token")||path.equals("/consumers/oauth2/v2.0/devicecode"));
        if(host.equals("graph.microsoft.com"))return authorization&&
          (method.equals("GET")&&(path.equals("/v1.0/me")||path.startsWith("/v1.0/me/drive/"))||
          method.equals("PUT")&&path.startsWith("/v1.0/me/drive/items/")&&path.endsWith(":/content"));
        return !authorization&&method.equals("GET")&&downloadHost(host);
    }
    private void cloudResult(JSONObject result){
        runOnUiThread(()->{if(web!=null&&isLocal(Uri.parse(web.getUrl())))web.evaluateJavascript("globalThis.evolyraCloudResponse(JSON.parse("+JSONObject.quote(result.toString())+"))",null);});
    }
    private void cloudHttp(String raw){
        JSONObject result=new JSONObject();
        HttpURLConnection conn=null;
        try{
            JSONObject r=new JSONObject(raw);
            String id=r.getString("id"),method=r.getString("method"),requestBody=r.optString("body");
            result.put("id",id);
            JSONObject headers=r.getJSONObject("headers");
            URI uri=URI.create(r.getString("url"));
            if(!id.matches("[0-9]{1,12}")||requestBody.length()>17000000||!validCloudUrl(uri,method,headers.has("Authorization")))throw new IOException("Request blocked");
            conn=(HttpURLConnection)uri.toURL().openConnection();
            conn.setInstanceFollowRedirects(false);conn.setConnectTimeout(30000);conn.setReadTimeout(60000);conn.setUseCaches(false);conn.setRequestMethod(method);
            Iterator<String> keys=headers.keys();
            while(keys.hasNext()){
                String key=keys.next();
                if(!Arrays.asList("Authorization","Content-Type","If-None-Match","X-Upload-Content-Type","X-Upload-Content-Length","Content-Range").contains(key))throw new IOException("Header blocked");
                conn.setRequestProperty(key,headers.getString(key));
            }
            if(!method.equals("GET")){
                byte[] body=requestBody.getBytes(StandardCharsets.UTF_8);conn.setDoOutput(true);conn.setFixedLengthStreamingMode(body.length);
                try(OutputStream out=conn.getOutputStream()){out.write(body);}
            }
            int status=conn.getResponseCode();
            InputStream stream=status>=400?conn.getErrorStream():conn.getInputStream();
            ByteArrayOutputStream buffer=new ByteArrayOutputStream();
            if(stream!=null)try(InputStream in=stream){
                byte[] chunk=new byte[8192];int n;
                while((n=in.read(chunk))!=-1){if(buffer.size()+n>17000000)throw new IOException("Response too large");buffer.write(chunk,0,n);}
            }
            result.put("status",status);result.put("body",buffer.toString("UTF-8"));result.put("location",Objects.toString(conn.getHeaderField("Location"),""));
        }catch(Exception error){try{result.put("error",true);}catch(JSONException ignored){}}
        finally{if(conn!=null)conn.disconnect();cloudResult(result);}
    }
    private String googleAuthId;
    private void finishGoogle(AuthorizationResult value){
        String id=googleAuthId;googleAuthId=null;
        if(id==null)return;
        JSONObject response=new JSONObject();
        try{
            response.put("id",id);
            if(value==null||value.getAccessToken()==null||value.getGrantedScopes()==null)response.put("error",true);
            else{
                JSONObject token=new JSONObject();
                token.put("access_token",value.getAccessToken());token.put("scope",String.join(" ",value.getGrantedScopes()));token.put("expires_in",3600);
                response.put("status",200);response.put("body",token.toString());
            }
        }catch(JSONException ignored){}
        cloudResult(response);
    }
    private void startGoogle(String id,String client){
        if(googleAuthId!=null){try{JSONObject r=new JSONObject();r.put("id",id);r.put("error",true);cloudResult(r);}catch(JSONException ignored){}return;}
        googleAuthId=id;
        if(!client.matches("[A-Za-z0-9_-]+\\.apps\\.googleusercontent\\.com")){finishGoogle(null);return;}
        try{
            AuthorizationRequest request=AuthorizationRequest.builder().setRequestedScopes(Arrays.asList(
                new Scope("openid"),new Scope("https://www.googleapis.com/auth/userinfo.email"),
                new Scope("https://www.googleapis.com/auth/drive.appdata"))).build();
            Identity.getAuthorizationClient(this).authorize(request)
                .addOnSuccessListener(result->{
                    if(result.hasResolution()){
                        try{startIntentSenderForResult(result.getPendingIntent().getIntentSender(),GOOGLE_AUTH,null,0,0,0);}
                        catch(Exception e){finishGoogle(null);}
                    }else finishGoogle(result);
                }).addOnFailureListener(e->finishGoogle(null));
        }catch(Exception e){finishGoogle(null);}
    }
    private ValueCallback<Uri[]> chooser;
    private File pending;

    @Override public void onCreate(Bundle saved) {
        super.onCreate(saved);
        getWindow().setStatusBarColor(Color.rgb(23,78,67));
        getWindow().setNavigationBarColor(Color.rgb(23,78,67));
        web = new WebView(this);
        FrameLayout frame = new FrameLayout(this);
        frame.setBackgroundColor(Color.rgb(228,233,223));
        frame.addView(web, new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        setContentView(frame);
        if(android.os.Build.VERSION.SDK_INT>=35) {
            frame.setOnApplyWindowInsetsListener((v,insets)->{
                android.graphics.Insets bars=insets.getInsets(WindowInsets.Type.systemBars()|WindowInsets.Type.displayCutout()|WindowInsets.Type.ime());
                v.setPadding(bars.left,bars.top,bars.right,bars.bottom);
                return insets;
            });
            frame.requestApplyInsets();
        }
        WebSettings settings=web.getSettings();
        settings.setJavaScriptEnabled(true);
        settings.setDomStorageEnabled(true);
        settings.setAllowFileAccess(false);
        // The OS file chooser may return a permission-granted content URI.
        settings.setAllowContentAccess(true);
        settings.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
        settings.setSupportMultipleWindows(false);
        settings.setJavaScriptCanOpenWindowsAutomatically(false);
        settings.setMediaPlaybackRequiresUserGesture(true);
        web.addJavascriptInterface(new NativeBridge(), "EvolyraAndroid");
        web.setWebViewClient(new WebViewClient(){
            @Override public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) {
                return !isLocal(r.getUrl()) || !r.getUrl().getPath().equals("/index.html");
            }
            @Override public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest r) {
                Uri u=r.getUrl();
                if(!isLocal(u)||!"GET".equals(r.getMethod()))return blocked();
                String path=u.getPath();
                String name="/".equals(path)?"index.html":path==null?"":path.substring(1);
                if(!ASSETS.contains(name))return blocked();
                try{
                    String type=name.endsWith(".html")?"text/html":name.endsWith(".css")?"text/css":name.endsWith(".js")?"application/javascript":name.endsWith(".png")?"image/png":name.endsWith(".ttf")?"font/ttf":"application/manifest+json";
                    return new WebResourceResponse(type,type.startsWith("text/")||type.contains("javascript")?"UTF-8":null,200,"OK",Collections.singletonMap("Cache-Control","no-store"),getAssets().open(name));
                }catch(IOException e){return blocked();}
            }
        });
        web.setWebChromeClient(new WebChromeClient(){
            @Override public boolean onShowFileChooser(WebView v,ValueCallback<Uri[]> callback,FileChooserParams options){
                if(chooser!=null)chooser.onReceiveValue(null);
                chooser=callback;
                try{startActivityForResult(options.createIntent(),PICK);}
                catch(Exception e){chooser.onReceiveValue(null);chooser=null;toast("No file picker available");}
                return true;
            }
            @Override public void onPermissionRequest(PermissionRequest request){request.deny();}
        });
        web.loadUrl(ORIGIN+"/index.html");
    }
    private static boolean isLocal(Uri uri){return "https".equals(uri.getScheme())&&HOST.equals(uri.getHost())&&(uri.getPort()==-1||uri.getPort()==443);}
    private static WebResourceResponse blocked(){return new WebResourceResponse("text/plain","UTF-8",403,"Forbidden",Collections.emptyMap(),new ByteArrayInputStream(new byte[0]));}
    private void toast(String message){runOnUiThread(()->Toast.makeText(this,message,Toast.LENGTH_LONG).show());}
    private class NativeBridge {
        @JavascriptInterface public void googleAuth(String json){
            try{JSONObject r=new JSONObject(json);String id=r.getString("id"),client=r.getString("client");
                if(id.matches("[0-9]{1,12}")&&client.length()<256)runOnUiThread(()->startGoogle(id,client));
            }catch(Exception ignored){}
        }
        @JavascriptInterface public void cloudRequest(String json){
            if(json!=null&&json.length()<=18000000)cloudExecutor.execute(()->cloudHttp(json));
        }
        @JavascriptInterface public void openCloudLogin(String url){
            try{
                URI u=URI.create(url);
                if(!"https".equals(u.getScheme())||u.getUserInfo()!=null||(u.getPort()!=-1&&u.getPort()!=443))return;
                String h=u.getHost(),p=u.getPath();
                if((("microsoft.com".equals(h)||"www.microsoft.com".equals(h))&&"/devicelogin".equals(p))||("login.microsoftonline.com".equals(h)&&"/common/oauth2/deviceauth".equals(p))){
                    runOnUiThread(()->{try{startActivity(new Intent(Intent.ACTION_VIEW,Uri.parse(url)));}catch(Exception e){toast("No browser available");}});
                }
            }catch(Exception ignored){}
        }
        @JavascriptInterface public void printPage(){
            runOnUiThread(()->{ if(!isLocal(Uri.parse(web.getUrl())))return;
                PrintManager manager=(PrintManager)getSystemService(PRINT_SERVICE);
                if(manager!=null)manager.print("Evolyra Life",web.createPrintDocumentAdapter("Evolyra Life"),null);
            });
        }
        @JavascriptInterface public void saveFile(String name,String mime,String data) {
            if(name==null||!name.matches("Evolyra[-A-Za-z0-9.]{1,100}\\.(evdiary|png)")||data==null||data.length()>86000000){toast("File is too large or unsupported");return;}
            try {
                File temp=File.createTempFile("export-", ".tmp", getCacheDir());
                try(OutputStream out=new FileOutputStream(temp)){out.write(Base64.decode(data,Base64.DEFAULT));}
                runOnUiThread(()->{
                    if(!isLocal(Uri.parse(web.getUrl()))||pending!=null){temp.delete();toast("Finish the current export first");return;}
                    pending=temp;
                    Intent intent=new Intent(Intent.ACTION_CREATE_DOCUMENT);
                    intent.addCategory(Intent.CATEGORY_OPENABLE);
                    intent.setType(name.endsWith(".png")?"image/png":"application/octet-stream");
                    intent.putExtra(Intent.EXTRA_TITLE,name);
                    try{startActivityForResult(intent,SAVE);}
                    catch(Exception e){pending.delete();pending=null;toast("No save location available");}
                });
            }catch(Exception e){toast("Could not prepare export");}
        }
    }
    @Override protected void onActivityResult(int code,int result,Intent data){
        super.onActivityResult(code,result,data);
        if(code==GOOGLE_AUTH){
            try{finishGoogle(result==RESULT_OK&&data!=null?Identity.getAuthorizationClient(this).getAuthorizationResultFromIntent(data):null);}
            catch(Exception e){finishGoogle(null);}
            return;
        }
        if(code==PICK&&chooser!=null){chooser.onReceiveValue(result==RESULT_OK?WebChromeClient.FileChooserParams.parseResult(result,data):null);chooser=null;}
        if(code==SAVE&&pending!=null){
            File file=pending;pending=null;
            if(result!=RESULT_OK||data==null||data.getData()==null){file.delete();toast("Export cancelled");return;}
            Uri dest=data.getData();
            new Thread(()->{try(InputStream in=new FileInputStream(file);OutputStream out=getContentResolver().openOutputStream(dest,"w")){
                if(out==null)throw new IOException();byte[] buf=new byte[32768];int count;while((count=in.read(buf))!=-1)out.write(buf,0,count);toast("Export saved");
            }catch(Exception e){toast("Could not save export");}finally{file.delete();}}).start();
        }
    }
    @Override public void onBackPressed(){
        web.evaluateJavascript("document.querySelector('#modal')?.open ? (document.querySelector('#modal').close(), 'closed') : 'exit'", result->{if(!"\"closed\"".equals(result))finish();});
    }
    @Override protected void onDestroy(){if(chooser!=null)chooser.onReceiveValue(null);if(pending!=null)pending.delete();web.removeJavascriptInterface("EvolyraAndroid");web.destroy();super.onDestroy();}
}
