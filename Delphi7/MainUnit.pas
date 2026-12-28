unit MainUnit;

interface

uses
  Windows, SysUtils, Classes, Graphics, Controls, Forms, Dialogs,
  StdCtrls, ComCtrls, ExtCtrls;

type
  TPrintItem = class
  public
    OriginalBytes: AnsiString;
    EditedBytes: AnsiString;
  end;

  TMainForm = class(TForm)
    TopPanel: TPanel;
    OpenButton: TButton;
    SaveButton: TButton;
    CountLabel: TLabel;
    ListView: TListView;
    EditPanel: TPanel;
    OriginalLabel: TLabel;
    OriginalMemo: TMemo;
    EditLabel: TLabel;
    EditMemo: TMemo;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure OpenClick(Sender: TObject);
    procedure SaveClick(Sender: TObject);
    procedure ListSelectItem(Sender: TObject; Item: TListItem;
      Selected: Boolean);
    procedure EditChange(Sender: TObject);
  private
    FItems: TList;
    FSourceBytes: AnsiString;
    FSourceFileName: string;
    procedure ClearItems;
    procedure ExtractPrints;
    procedure AddItem(const Expr: AnsiString);
    function ReadWholeFile(const FileName: string): AnsiString;
    procedure WriteWholeFile(const FileName: string; const Data: AnsiString);
    function HasCyrillicUTF8(const S: AnsiString): Boolean;
    function DisplayUTF8(const S: AnsiString): string;
    function EncodeUTF8(const S: string): AnsiString;
    function CountUTF8Chars(const S: AnsiString): Integer;
    function ParsePrintAt(const S: AnsiString; StartPos: Integer;
      out EndPos: Integer): AnsiString;
    function ReplaceAllBytes(const Source, OldText,
      NewText: AnsiString): AnsiString;
    function IsIdentifierChar(C: AnsiChar): Boolean;
  end;

var
  MainForm: TMainForm;

implementation

{$R *.dfm}

procedure TMainForm.FormCreate(Sender: TObject);
begin
  FItems := TList.Create;
  SaveButton.Enabled := False;
  OriginalMemo.ReadOnly := True;
end;

procedure TMainForm.FormDestroy(Sender: TObject);
begin
  ClearItems;
  FItems.Free;
end;

procedure TMainForm.ClearItems;
var
  I: Integer;
begin
  if FItems = nil then Exit;
  for I := 0 to FItems.Count - 1 do
    TPrintItem(FItems[I]).Free;
  FItems.Clear;
  ListView.Items.Clear;
end;

function TMainForm.ReadWholeFile(const FileName: string): AnsiString;
var
  Stream: TFileStream;
begin
  Stream := TFileStream.Create(FileName, fmOpenRead or fmShareDenyWrite);
  try
    SetLength(Result, Stream.Size);
    if Stream.Size > 0 then
      Stream.ReadBuffer(Result[1], Stream.Size);
  finally
    Stream.Free;
  end;
end;

procedure TMainForm.WriteWholeFile(const FileName: string;
  const Data: AnsiString);
var
  Stream: TFileStream;
begin
  Stream := TFileStream.Create(FileName, fmCreate);
  try
    if Length(Data) > 0 then
      Stream.WriteBuffer(Data[1], Length(Data));
  finally
    Stream.Free;
  end;
end;

function TMainForm.HasCyrillicUTF8(const S: AnsiString): Boolean;
var
  I: Integer;
  B1, B2: Byte;
begin
  Result := False;
  I := 1;
  while I < Length(S) do
  begin
    B1 := Byte(S[I]);
    B2 := Byte(S[I + 1]);

    { Cyrillic UTF-8 letters. The previous version stopped D1 at $8F,
      which missed many common Russian lowercase letters (р-я). }
    if ((B1 = $D0) or (B1 = $D1) or
        (B1 = $D2) or (B1 = $D3)) and
       (B2 >= $80) and (B2 <= $BF) then
    begin
      Result := True;
      Exit;
    end;
    Inc(I);
  end;
end;

function TMainForm.DisplayUTF8(const S: AnsiString): string;
var
  W: WideString;
begin
  W := UTF8Decode(S);
  Result := WideCharToString(PWideChar(W));
end;

function TMainForm.EncodeUTF8(const S: string): AnsiString;
begin
  Result := UTF8Encode(WideString(S));
end;

function TMainForm.CountUTF8Chars(const S: AnsiString): Integer;
var
  I: Integer;
  B: Byte;
begin
  Result := 0;
  for I := 1 to Length(S) do
  begin
    B := Byte(S[I]);
    if (B and $C0) <> $80 then
      Inc(Result);
  end;
end;

function TMainForm.IsIdentifierChar(C: AnsiChar): Boolean;
begin
  Result := ((C >= 'a') and (C <= 'z')) or
            ((C >= 'A') and (C <= 'Z')) or
            ((C >= '0') and (C <= '9')) or (C = '_');
end;

function TMainForm.ParsePrintAt(const S: AnsiString; StartPos: Integer;
  out EndPos: Integer): AnsiString;
var
  P, Depth: Integer;
  InString, Escaped: Boolean;
begin
  Result := '';
  EndPos := StartPos;
  P := StartPos + Length('lcd.print');
  while (P <= Length(S)) and (S[P] <= ' ') do
    Inc(P);
  if (P > Length(S)) or (S[P] <> '(') then Exit;

  Depth := 0;
  InString := False;
  Escaped := False;
  while P <= Length(S) do
  begin
    if InString then
    begin
      if Escaped then
        Escaped := False
      else if S[P] = '\' then
        Escaped := True
      else if S[P] = '"' then
        InString := False;
    end
    else
    begin
      if S[P] = '"' then
        InString := True
      else if S[P] = '(' then
        Inc(Depth)
      else if S[P] = ')' then
      begin
        Dec(Depth);
        if Depth = 0 then
        begin
          EndPos := P;
          Result := Copy(S, StartPos, EndPos - StartPos + 1);
          Exit;
        end;
      end;
    end;
    Inc(P);
  end;
end;

procedure TMainForm.AddItem(const Expr: AnsiString);
var
  I: Integer;
  Obj: TPrintItem;
  LI: TListItem;
begin
  for I := 0 to FItems.Count - 1 do
    if TPrintItem(FItems[I]).OriginalBytes = Expr then Exit;

  Obj := TPrintItem.Create;
  Obj.OriginalBytes := Expr;
  Obj.EditedBytes := Expr;
  FItems.Add(Obj);

  LI := ListView.Items.Add;
  LI.Caption := IntToStr(FItems.Count);
  LI.SubItems.Add(DisplayUTF8(Expr));
  LI.Data := Obj;
end;

procedure TMainForm.ExtractPrints;
var
  P, E: Integer;
  Expr: AnsiString;
begin
  ClearItems;
  P := 1;
  while P <= Length(FSourceBytes) - Length('lcd.print') + 1 do
  begin
    if Copy(FSourceBytes, P, Length('lcd.print')) = 'lcd.print' then
    begin
      if (P = 1) or not IsIdentifierChar(FSourceBytes[P - 1]) then
      begin
        Expr := ParsePrintAt(FSourceBytes, P, E);
        if Expr <> '' then
        begin
          if HasCyrillicUTF8(Expr) then
            AddItem(Expr);
          P := E + 1;
          Continue;
        end;
      end;
    end;
    Inc(P);
  end;

  CountLabel.Caption := Format('Found %d unique Russian LCD expressions',
    [FItems.Count]);
  SaveButton.Enabled := FItems.Count > 0;
end;

procedure TMainForm.OpenClick(Sender: TObject);
var
  Dialog: TOpenDialog;
begin
  Dialog := TOpenDialog.Create(Self);
  try
    Dialog.Filter := 'Arduino source and text|*.ino;*.txt|All files|*.*';
    Dialog.Title := 'Open Print.ino or text file';
    if not Dialog.Execute then Exit;

    FSourceBytes := ReadWholeFile(Dialog.FileName);
    FSourceFileName := Dialog.FileName;
    ExtractPrints;
    OriginalMemo.Clear;
    EditMemo.Clear;
  finally
    Dialog.Free;
  end;
end;

procedure TMainForm.ListSelectItem(Sender: TObject; Item: TListItem;
  Selected: Boolean);
var
  Obj: TPrintItem;
begin
  if not Selected then Exit;
  Obj := TPrintItem(Item.Data);

  OriginalMemo.Text := DisplayUTF8(Obj.OriginalBytes);
  EditMemo.OnChange := nil;
  EditMemo.Text := DisplayUTF8(Obj.EditedBytes);
  EditMemo.OnChange := EditChange;

  CountLabel.Caption := Format('Original: %d | Edited: %d characters',
    [CountUTF8Chars(Obj.OriginalBytes),
     CountUTF8Chars(Obj.EditedBytes)]);
end;

procedure TMainForm.EditChange(Sender: TObject);
var
  Obj: TPrintItem;
begin
  if ListView.Selected = nil then Exit;
  Obj := TPrintItem(ListView.Selected.Data);
  Obj.EditedBytes := EncodeUTF8(EditMemo.Text);

  CountLabel.Caption := Format('Original: %d | Edited: %d characters',
    [CountUTF8Chars(Obj.OriginalBytes),
     CountUTF8Chars(Obj.EditedBytes)]);
end;

function TMainForm.ReplaceAllBytes(const Source, OldText,
  NewText: AnsiString): AnsiString;
var
  P, LastPos, OldLen: Integer;
begin
  Result := '';
  if OldText = '' then
  begin
    Result := Source;
    Exit;
  end;

  P := 1;
  LastPos := 1;
  OldLen := Length(OldText);
  while P <= Length(Source) - OldLen + 1 do
  begin
    if Copy(Source, P, OldLen) = OldText then
    begin
      Result := Result + Copy(Source, LastPos, P - LastPos) + NewText;
      Inc(P, OldLen);
      LastPos := P;
    end
    else
      Inc(P);
  end;
  Result := Result + Copy(Source, LastPos, MaxInt);
end;

procedure TMainForm.SaveClick(Sender: TObject);
var
  Dialog: TSaveDialog;
  I: Integer;
  Obj: TPrintItem;
  OutputBytes: AnsiString;
begin
  Dialog := TSaveDialog.Create(Self);
  try
    Dialog.Filter := 'Arduino source|*.ino|Text file|*.txt|All files|*.*';
    Dialog.DefaultExt := 'ino';
    Dialog.FileName := ChangeFileExt(ExtractFileName(FSourceFileName),
      '_EN.ino');
    Dialog.Title := 'Save translated copy';
    if not Dialog.Execute then Exit;

    OutputBytes := FSourceBytes;
    for I := 0 to FItems.Count - 1 do
    begin
      Obj := TPrintItem(FItems[I]);
      OutputBytes := ReplaceAllBytes(OutputBytes, Obj.OriginalBytes,
        Obj.EditedBytes);
    end;

    WriteWholeFile(Dialog.FileName, OutputBytes);
    ShowMessage('Saved translated file:' + #13#10 + Dialog.FileName);
  finally
    Dialog.Free;
  end;
end;

end.
