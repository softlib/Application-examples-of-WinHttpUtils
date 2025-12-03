unit uWinHttpUtils;
{
  Authorization 是采用 basic auth 授权方式验证客户端请求，baiAuthorization 请求头对应的值du是 (basic base64编码)

  https://docs.microsoft.com/zh-cn/windows/win32/winhttp/winhttprequestoption
}

{
  我在做一个采集程序，需要登录，用WinHttp.WinHttpRequest.5.1提交用户名和密码后，获取到Cookie，
  再提交Cookie到要获取内容的页面，这些都一切正常，
  但是对于一种情况却出问题了，当这个页面自身也要set-cookie的时候，
  提交Cookie获取该页面数据的时候却出现“处理 URL 时服务器出错。请与系统管理员联系。”，
  不提交Cookie获取该页面直接跳登录页面。请问这种情况怎么解决？

}

interface
Uses
  System.SysUtils,
  System.TypInfo, System.DateUtils, System.Types, System.Classes, System.Variants, WinHttp_TLB,
  Winapi.ActiveX, Vcl.AxCtrls,dialogs;

  const
    // HttpRequest SetCredentials flags.
      HTTPREQUEST_PROXYSETTING_DEFAULT   = 0;  // 默认代理设置，等效于 HTTPREQUEST_PROXYSETTING_PRECONFIG 。
      HTTPREQUEST_PROXYSETTING_PRECONFIG = 0;  // 指示应从注册表获取代理设置。 假定已运行Proxycfg.exe。 如果尚未运行Proxycfg.exe并指定了HTTPREQUEST_PROXYSETTING_PRECONFIG，则该行为等效于HTTPREQUEST_PROXYSETTING_DIRECT。
      HTTPREQUEST_PROXYSETTING_DIRECT    = 1;  // 指示应直接访问所有HTTP和HTTPS服务器。 如果没有代理服务器，请使用此命令。
      HTTPREQUEST_PROXYSETTING_PROXY     = 2; // 指示用户必须填写代理服务器主机地址和密码且不能为空


  type
    TWinHttpRequest=class
      private
        FHttp: IWinHttpRequest;  // WinHTTP.WinHTTPRequest.5.1
        FCustomHeaders:TStrings;
        FAsynchronous:Boolean;
        FHandleRedirects:Boolean;
        FBasicAuthentication:Boolean;
        FEnableHttp1_1:boolean;
        FSslErrorIgnoreFlags:boolean;
        FSecureProtocols:boolean;
        FContentType:string;
        FAcceptCharSet:string;
        FAcceptEncoding:string;
        FAcceptLanguage:string;
        FAccept:string;
        FUserAgent:string;
        FUsername,FPassword:string;
        FProxyServer,FProxyPassword:string;
        FUseProxy:boolean;
        FAllowCookie:boolean;
        FCookieText:string;

        FResolveTimeout,FConnectTimeout,FSendTimeout,FReceieTimeout:Integer;
        function GetCustomHeaderValue(const AName: string): string;
        procedure SetCustomHeaderValue(const AName, Value: string);
      public
        constructor Create;
        destructor Destroy;override;
        function Post(AUrl: string;const ABodyText: TStrings;const AResultStream: TStream): integer;
        function Get(AUrl: string; const AResultStream: TStream): integer;
      public
        property Asynchronous:Boolean read FAsynchronous write FAsynchronous;
        property HandleRedirects:Boolean read FHandleRedirects write FHandleRedirects;

        property ResolveTimeout:Integer read FResolveTimeout write FResolveTimeout;
        property ConnectTimeout:Integer read FConnectTimeOut write FConnectTimeOut;
        property SendTimeout:Integer read FSendTimeOut write FSendTimeOut;
        property ReceieTimeout:Integer read FReceieTimeOut write FReceieTimeOut;

        property BasicAuthentication:Boolean read FBasicAuthentication write FBasicAuthentication;
        property EnableHttp1_1:Boolean read FEnableHttp1_1 write FEnableHttp1_1;
        property SslErrorIgnoreFlags:Boolean read FSslErrorIgnoreFlags write FSslErrorIgnoreFlags;
        property SecureProtocols:Boolean read FSecureProtocols write FSecureProtocols;

        property UseProxy:Boolean read FUseProxy write FUseProxy;
        property AllowCookie:Boolean read FAllowCookie write FAllowCookie;
        property CookieText:string read FCookieText write FCookieText;


        property ContentType:string read FContentType write FContentType;
        property AcceptCharSet:string read FAcceptCharSet write FAcceptCharSet;
        property AcceptEncoding:string read FAcceptEncoding write FAcceptEncoding;
        property AcceptLanguage:string read FAcceptLanguage write FAcceptLanguage;
        property Accept:string read FAccept write FAccept;
        property UserAgent:string read FUserAgent write FUserAgent;
        property CustomHeaders[const AName: string]: string read GetCustomHeaderValue write SetCustomHeaderValue;
        property Username:string read FUsername write FUsername;
        property Password:string read FPassword write FPassword;

        property ProxyServer:string read FProxyServer write FProxyServer;
        property ProxyPassword:string read FProxyPassword write FProxyPassword;

    end;

implementation

Type
  THTTPAccept = ( aDefault, aJSON, aXML );
  THTTPRequestType = ( rGET, rPOST );

Const
  HTTPREQUEST_SETCREDENTIALS_FOR_SERVER = 0;
  HTTPREQUEST_SETCREDENTIALS_FOR_PROXY  = 1;

Function WinHTTP( RequestType: THTTPRequestType; URL, ADUserName, ADPassword: String; ResultStream: TStream;
                  Accept: THTTPAccept = aDefault; ABodyText: String = ''; ContentType: THTTPAccept = aDefault ): Integer;
const
  RequestTypeStr: Array[THTTPRequestType] of string = ( 'GET', 'POST' );
var
  Http: IWinHttpRequest;
  HttpStream: IStream;
  OleStream: TOleStream;
Begin
  HttpStream := nil;
  OleStream  := nil;
  Http := CoWinHttpRequest.Create;

  Http.Option[4]:=13056;// 忽略错误标志
  Http.Option[6]:=True;// 为 True 时，当请求页面重定向跳转时自动跳转；为False 则不自动跳转，截取服务端返回的302状态。

  Try
    // 打开需要用户名密码验证的网页
    Http.Open( RequestTypeStr[RequestType], URL, False ); //同步模式

   //身份认证 ，微软WindowsHTTP服务(WinHTTP)完全支持客户端使用微软身份认证协议。
   // 注意 WinHTTP5.1中，身份认证默认是禁用的
   // https://blog.csdn.net/edger2heaven/article/details/45643947
    if ADUserName <> '' then
    Begin
      Http.SetAutoLogonPolicy( AutoLogonPolicy_Never );
      Http.SetCredentials( ADUserName, ADPassword, HTTPREQUEST_SETCREDENTIALS_FOR_SERVER );
    End
    Else
      Http.SetAutoLogonPolicy( AutoLogonPolicy_Always );

    // 接受数据类型
    Case Accept of
      aJSON: Http.SetRequestHeader( 'accept', 'application/json' );
      aXML : Http.SetRequestHeader( 'accept', 'application/xml' );
    End;
    case RequestType of
      rGET: Http.Send(EmptyParam);
      rPOST:
        begin
          case ContentType of
            aJSON: Http.SetRequestHeader( 'Content-Type', 'application/json' );
            aXML: Http.SetRequestHeader( 'Content-Type', 'application/xml' );
          end;
          Http.SetRequestHeader( 'Content-Length', IntToStr(Length(ABodyText)) );
          Http.Send(ABodyText);
        end;
    end;

    Result := Http.Status;
    HttpStream := IUnknown(http.ResponseStream) as IStream;
    OleStream  := TOleStream.Create(HttpStream);
    OleStream.Position := 0;
    ResultStream.CopyFrom( OleStream, OleStream.Size );
  Finally
    OleStream.Free;
    HttpStream := nil;
    Http := nil;
  End;
End;

{ TWinHttpRequest }

constructor TWinHttpRequest.Create;
begin
 FHttp:=nil;
 FAllowCookie:=False;
 FCookieText:='';
 FUseProxy:=False;
 FEnableHttp1_1:=True;
 FSslErrorIgnoreFlags:=True;
 FSecureProtocols:=False;
 FResolveTimeout:=0;
 FConnectTimeout:=0;
 FSendTimeout:=0;
 FReceieTimeout:=0;
 FCustomHeaders:=TStringList.Create;
 FHttp := CoWinHttpRequest.Create;
end;

destructor TWinHttpRequest.Destroy;
begin
  FreeAndNil(FCustomHeaders);
  FHttp:=nil;
  inherited;
end;

function TWinHttpRequest.GetCustomHeaderValue(const AName: string): string;
begin
  if Not Assigned(FHttp) then Exit;
  Result := FCustomHeaders.Values[AName];
end;


procedure TWinHttpRequest.SetCustomHeaderValue(const AName, Value: string);
begin
 if Not Assigned(FHttp) then Exit;
 if ''=trim(Value) then Exit;
 
 FCustomHeaders.Values[AName] := Value;
end;


function TWinHttpRequest.Post(AUrl{目标地址}: string;const ABodyText{提交参数}: TStrings;const AResultStream{返回结果}: TStream): integer;
var
 HttpStream: IStream;
 OleStream: TOleStream;
  i: Integer;
begin
  try
    if Not Assigned(FHttp) then Exit;

    if FEnableHttp1_1 then
      FHttp.Option[17]:=FEnableHttp1_1;

    if FSslErrorIgnoreFlags then
       FHttp.Option[4]:=13056;// 忽略错误标志

    if FSecureProtocols then
       FHttp.Option[9]:=2720;

    FHttp.Option[6]:=FHandleRedirects;
    FHttp.Open('POST', AUrl, FAsynchronous );

    // See https://docs.microsoft.com/zh-cn/windows/win32/winhttp/iwinhttprequest-setproxy?redirectedfrom=MSDN
    if FUseProxy then
    begin //使用代理服务器进行连接
      if (Self.FProxyServer<>'') then
        // 例如：FHttp.SetProxy(HTTPREQUEST_PROXYSETTING_PROXY,'proxy_server:80','*.microsoft.com');
        FHttp.SetProxy(HTTPREQUEST_PROXYSETTING_PROXY,Self.FProxyServer,Self.ProxyPassword);
    end
    else //未使用代理服务器
      FHttp.SetProxy(HTTPREQUEST_PROXYSETTING_DIRECT,'','');



    //设置操作超时时间 ，以毫秒为单位
    FHttp.SetTimeouts(FResolveTimeout,FConnectTimeOut,SendTimeOut,ReceieTimeOut);

    if ''<>FContentType then
      FHttp.SetRequestHeader( 'Content-Type', FContentType)
    else
      FHttp.SetRequestHeader( 'Content-Type', 'application/x-www-form-urlencoded; charset=utf-8');


    if ''<>AcceptCharSet then
      FHttp.SetRequestHeader( 'Accept-CharSet', AcceptCharSet);

    if ''<>AcceptEncoding then
      FHttp.SetRequestHeader( 'Accept-Encoding', AcceptEncoding);

    if ''<>AcceptLanguage then
      FHttp.SetRequestHeader( 'Accept-Language', AcceptLanguage);

    if ''<>Accept then
      FHttp.SetRequestHeader( 'Accept', Accept)
    else
      FHttp.SetRequestHeader( 'Accept', '*/*');

    if ''<>Accept then
      FHttp.SetRequestHeader( 'User-Agent', UserAgent)
    else
      FHttp.SetRequestHeader( 'User-Agent', 'Mozilla/4.0');

    if FAllowCookie then
    begin
      if FCookieText<>'' then
      begin
         FHttp.SetRequestHeader( 'Cookie', 'useless_value'); //根据 MSDN 的建议，设置Cookie之前，先设置一个无用的值
         FHttp.SetRequestHeader( 'Cookie', FCookieText);
      end;
    end;

    if FCustomHeaders.Count>0 then
    begin
      for i :=0 to FCustomHeaders.Count-1 do
       FHttp.SetRequestHeader( FCustomHeaders.Names[i], FCustomHeaders.ValueFromIndex[i]);
    end;

    if FBasicAuthentication then
    begin
      if FUserName <> '' then
      Begin
        // SetAutoLogonPolicy 指定当前的自动登录策略。
        FHttp.SetAutoLogonPolicy( AutoLogonPolicy_Never ); // 2=AutoLogonPolicy_Never 即为不自动发送用户凭证
        FHttp.SetCredentials( FUserName, FPassword, HTTPREQUEST_SETCREDENTIALS_FOR_SERVER );
      End
    end
    else
      // See https://docs.microsoft.com/zh-cn/windows/win32/winhttp/winhttprequestautologonpolicy
      // SetAutoLogonPolicy 指定当前的自动登录策略。
      FHttp.SetAutoLogonPolicy( AutoLogonPolicy_Always );  // 0=AutoLogonPolicy_Always 即为使用默认凭据对所有请求执行经过身份验证的登录。

    FHttp.Send(Trim(ABodyText.Text).Replace(sLineBreak,'&'));

    { Status 响应状态码
      1.状态为200表示已检索到资源。
      2.状态为401指示服务器需要身份验证 （requires authentication）
      3.状态为407指示代理需要身份验证 （requires authentication）
      4.任何其他状态都是异常的(Unexpected Status)。
    }

    Result := FHttp.Status;
    HttpStream := IUnknown(Fhttp.ResponseStream) as IStream;
    OleStream  := TOleStream.Create(HttpStream);
    OleStream.Position := 0;
    AResultStream.CopyFrom( OleStream, OleStream.Size );

  finally
    OleStream.Free;
    HttpStream := nil;
    FHttp := nil;
  end;
end;

function TWinHttpRequest.Get(AUrl: string;const AResultStream: TStream): integer;
var
 HttpStream: IStream;
 OleStream: TOleStream;
  i: Integer;
begin
  try
    if Not Assigned(FHttp) then Exit;

    if FEnableHttp1_1 then
      FHttp.Option[17]:=FEnableHttp1_1;

    if FSslErrorIgnoreFlags then
       FHttp.Option[4]:=13056;// 忽略错误标志

    if FSecureProtocols then
       FHttp.Option[9]:=2720;

    // See https://docs.microsoft.com/zh-cn/windows/win32/winhttp/iwinhttprequest-setproxy?redirectedfrom=MSDN
    if FUseProxy then
    begin //使用代理服务器进行连接
      if (Self.FProxyServer<>'') then
        // 例如：FHttp.SetProxy(HTTPREQUEST_PROXYSETTING_PROXY,'proxy_server:80','*.microsoft.com');
        FHttp.SetProxy(HTTPREQUEST_PROXYSETTING_PROXY,Self.FProxyServer,Self.ProxyPassword);
    end
    else //未使用代理服务器
      FHttp.SetProxy(HTTPREQUEST_PROXYSETTING_DIRECT,'','');


    FHttp.Option[6]:=FHandleRedirects;
    FHttp.Open('GET', AUrl, FAsynchronous );

    //设置操作超时时间 ，以毫秒为单位
    FHttp.SetTimeouts(FResolveTimeout,FConnectTimeOut,SendTimeOut,ReceieTimeOut);

    if ''<>FContentType then
      FHttp.SetRequestHeader( 'Content-Type', FContentType);


    if ''<>AcceptCharSet then
      FHttp.SetRequestHeader( 'Accept-CharSet', AcceptCharSet);

    if ''<>AcceptEncoding then
      FHttp.SetRequestHeader( 'Accept-Encoding', AcceptEncoding);

    if ''<>AcceptLanguage then
      FHttp.SetRequestHeader( 'Accept-Language', AcceptLanguage);

    if ''<>Accept then
      FHttp.SetRequestHeader( 'Accept', Accept)
    else
      FHttp.SetRequestHeader( 'Accept', '*/*');

    if ''<>Accept then
      FHttp.SetRequestHeader( 'User-Agent', UserAgent)
    else
      FHttp.SetRequestHeader( 'User-Agent', 'Mozilla/4.0');

    if FAllowCookie then
    begin
      if FCookieText<>'' then
      begin
         FHttp.SetRequestHeader( 'Cookie', 'useless_value'); //根据 MSDN 的建议，设置Cookie之前，先设置一个无用的值
         FHttp.SetRequestHeader( 'Cookie', FCookieText);
      end;
    end;



    if FCustomHeaders.Count>0 then
    begin
      for i :=0 to FCustomHeaders.Count-1 do
       FHttp.SetRequestHeader( FCustomHeaders.Names[i], FCustomHeaders.ValueFromIndex[i]);
    end;

    if FBasicAuthentication then
    begin
      if FUserName <> '' then
      Begin
        FHttp.SetAutoLogonPolicy( AutoLogonPolicy_Never );
        FHttp.SetCredentials( FUserName, FPassword, HTTPREQUEST_SETCREDENTIALS_FOR_SERVER );
      End
    end
    else
      FHttp.SetAutoLogonPolicy( AutoLogonPolicy_Always );

    FHttp.Send(null);

    Result := FHttp.Status;
    HttpStream := IUnknown(Fhttp.ResponseStream) as IStream;
    OleStream  := TOleStream.Create(HttpStream);
    OleStream.Position := 0;
    AResultStream.CopyFrom( OleStream, OleStream.Size );

   // ShowMessage( FHttp.GetAllResponseHeaders);
   // ShowMessage( FHttp.GetResponseHeader('Set-Cookie'));


  finally
    OleStream.Free;
    HttpStream := nil;
    FHttp := nil;
  end;
end;

end.
