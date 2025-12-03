unit Unit1;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants, System.Classes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls;

type
  TForm1 = class(TForm)
    Button1: TButton;
    Edit1: TEdit;
    Label1: TLabel;
    procedure Button1Click(Sender: TObject);
  private
    { Private declarations }
  public
    { Public declarations }
  end;

var
  Form1: TForm1;

implementation
uses uWinHttpUtils,ActiveX,MyStrUtils,MyIOUtils,strUtils,JsonDataObjects;

{$R *.dfm}

function HttpGet(AUrl: string): string;
var
  wHttp: TWinHttpRequest;
  vRsp: TStringStream;

begin
  ActiveX.CoInitialize(nil);
  try
  vRsp := TStringStream.Create('', TEncoding.GetEncoding(65001));
  wHttp := TWinHttpRequest.Create;
  wHttp.Asynchronous := False;
  wHttp.HandleRedirects := false;
  wHttp.ConnectTimeout := 20000; // 2秒0秒
  wHttp.ContentType := 'application/x-www-form-urlencoded; charset=UTF-8';
  wHttp.AcceptCharSet := 'utf-8';
  wHttp.AcceptEncoding := '65001';  //如果发送“gzip, deflat”，会返回 gzip, deflate 压缩过的编码
  wHttp.AcceptLanguage := 'zh-CN,zh;q=0.9';   //用户系统语言
  wHttp.Accept := 'application/json, text/javascript, */*; q=0.01';   //接受数据类型
  wHttp.UserAgent :=
    'Mozilla/5.0 (Windows NT 6.1; WOW64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/70.0.3538.25 Safari/537.36 Core/1.70.3704.400';
  wHttp.CustomHeaders['Host']:='www.shobserver.com';
  wHttp.CustomHeaders['X-Requested-With']:='XMLHttpRequest';

  wHttp.Get(AUrl, vRsp);
  result:=vRsp.DataString;

  finally
    vRsp.Free;
    wHttp.Free;
    ActiveX.CoUninitialize;
  end;
end;

function GetArticleURLArray(const vJson:string):TArray<string>;
var
  Obj: TJsonObject;
  ItemCount,i:integer;
  resURL:String;
begin
  Obj := TJsonObject.Parse(vJson) as TJsonObject;
  try
   ItemCount:=Obj['response']['datas'].Count;
   for i := 0 to ItemCount-1 do
   begin
      if Not Obj['response']['datas'].Items[i].IsNull then
      begin
       resURL:=Obj['response']['datas'].Items[i].S['url'];
       if pos('.html',lowercase(resURL))>0 then
       begin
         setlength(Result,length(result)+1);
         result[length(result)-1]:=resURL+'|'+Obj['response']['datas'].Items[i].S['ptime'];
       end;
      end;
   end;

  finally
    Obj.Free;
  end;
end;


procedure TForm1.Button1Click(Sender: TObject);
var
 vJsonText,vHtmlText:string;
 urls:TArray<string>;
 sMsg,sUrl,sRiqi:string;
 sTitle,sZhenwen:string;
 trsList:TStrings;
begin
  Button1.Enabled:=false;Button1.Caption:='正在下载';
  trsList:=TStringList.Create;

  try
    vJsonText:= HttpGet('http://app.nxnews.net/ningxia/cfwz/tt/index_v2.json');
    if pos('获取数据成功',vJsonText)>0 then
    begin
     // Memo1.Text:=vJsonText;
      urls:=GetArticleURLArray(vJsonText);
    //  showmessage(arraytostring(urls,slinebreak));
      //下载头条新闻文章
      for sMsg in urls do
      begin
         application.ProcessMessages;
         sUrl:=copy(sMsg,1,pos('|',sMsg)-1);
         sRiqi:=copy(sMsg,pos('|',sMsg)+1);
         sRiqi:=copy(sRiqi,1,pos(' ',sRiqi)-1);

         MyIOUtils.CreateDir(edit1.Text+'\'+sRiqi);

         vHtmlText:= HttpGet(sUrl);
         MyStrUtils.DeletePartText(vHtmlText,'<article>',[dfbefore]);
         MyStrUtils.DeletePartText(vHtmlText,'</article>',[dfafter]);
         MyStrUtils.DeletePartText(vHtmlText,'</section>',[dfafter],false);

         sTitle:=MyStrUtils.GetCenterStr(vHtmlText,'<h2>','</h2>');

         trsList.Clear;
         MyStrUtils.RemoveHtmlTags(sTitle);
         trsList.Add(sTitle);

         sZhenwen:=MyStrUtils.GetCenterStr(vHtmlText,'<section class="content">','</section>');

         sZhenwen:=sZhenwen.Replace('</p>',slinebreak+'　　',[rfReplaceAll, rfIgnoreCase]);
         sZhenwen:=sZhenwen.Replace('<p>','',[rfReplaceAll, rfIgnoreCase])
         .Replace('&nbsp;','',[rfReplaceAll, rfIgnoreCase]);

         MyStrUtils.RemoveHtmlTags(sZhenwen);
         sZhenwen:=sZhenwen.Replace('↓','').Replace('    　　','　　')
           .Replace('　　　　','　　').Replace('　　　　','　　');

         trsList.Add(sZhenwen);

         //Memo1.Text:=sZhenwen;


         sTitle:=mystrutils.RemoveLineBreaks(sTitle);
         sTitle:=sTitle.Replace('|','').Replace('*','').Replace('/','').Replace('\','')
             .Replace(':','：').Replace('?','？').Replace('>','〉〈').Replace('<','〈').Replace('"','“');

         trsList.SaveToFile(edit1.Text+'\'+sRiqi+'\'+sTitle+'.TXT');

         trsList.Clear;

       //  break;


      end;


     showmessage('下载完毕！');

    end;
  finally
    freeandnil(trsList);
    Button1.Enabled:=true;Button1.Caption:='开始下载';
  end;
end;

end.
