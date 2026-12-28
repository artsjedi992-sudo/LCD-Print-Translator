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
    FSourceCodePage: Cardinal;
    procedure ClearItems;
    procedure ExtractPrints;
    procedure AddItem(const Expr: AnsiString);
    function ReadWholeFile(const FileName: string): AnsiString;
    procedure WriteWholeFile(const FileName: string; const Data: AnsiString);
    function HasCyrillic(const S: AnsiString): Boolean;
    function DetectCodePage(const S: AnsiString): Cardinal;
    function IsValidUTF8(const S: AnsiString): Boolean;
    function DisplayUTF8(const S: AnsiString): string;
    function EncodeSourceText(const S: string): AnsiString;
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
  FSourceCodePage := CP_UTF8;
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

function TMainForm.IsValidUTF8(const S: AnsiString): Boolean;
var
  I, N: Integer;
  B: Byte;
begin
  Result := False;
  I := 1;
  while I <= Length(S) do
  begin
    B := Byte(S[I]);
    if B < $80 then
      Inc(I)
    else if (B >= $C2) and (B <= $DF) then
    begin
      N := 2;
      if I + N - 1 > Length(S) then Exit;
      if (Byte(S[I + 1]) < $80) or (Byte(S[I + 1]) > $BF) then Exit;
      Inc(I, N);
    end
    else if (B >= $E0) and (B <= $EF) then
    begin
      N := 3;
      if I + N - 1 > Length(S) then Exit;
      if (Byte(S[I + 1]) < $80) or (Byte(S[I + 1]) > $BF) then Exit;
      if (Byte(S[I + 2]) < $80) or (Byte(S[I + 2]) > $BF) then Exit;
      if (B = $E0) and (Byte(S[I + 1]) < $A0) then Exit;
      if (B = $ED) and (Byte(S[I + 1]) >= $A0) then Exit;
      Inc(I, N);
    end
    else if (B >= $F0) and (B <= $F4) then
    begin
      N := 4;
      if I + N - 1 > Length(S) then Exit;
      if (Byte(S[I + 1]) < $80) or (Byte(S[I + 1]) > $BF) then Exit;
      if (Byte(S[I + 2]) < $80) or (Byte(S[I + 2]) > $BF) then Exit;
      if (Byte(S[I + 3]) < $80) or (Byte(S[I + 3]) > $BF) then Exit;
      if (B = $F0) and (Byte(S[I + 1]) < $90) then Exit;
      if (B = $F4) and (Byte(S[I + 1]) > $8F) then Exit;
      Inc(I, N);
    end
    else Exit;
  end;
  Result := True;
end;

function TMainForm.DetectCodePage(const S: AnsiString): Cardinal;
begin
  { UTF-8 BOM or a valid UTF-8 byte stream. Older Arduino files are often
    saved as Windows-1251, so invalid UTF-8 is treated as CP1251. }
  if (Length(S) >= 3) and (Byte(S[1]) = $EF) and
     (Byte(S[2]) = $BB) and (Byte(S[3]) = $BF) then
    Result := CP_UTF8
  else if IsValidUTF8(S) then
    Result := CP_UTF8
  else
    Result := 1251;
end;

function TMainForm.HasCyrillic(const S: AnsiString): Boolean;
var
  I: Integer;
  B1, B2: Byte;
begin
  Result := False;
  if FSourceCodePage = CP_UTF8 then
  begin
    I := 1;
    while I < Length(S) do
    begin
      B1 := Byte(S[I]);
      B2 := Byte(S[I + 1]);
      if ((B1 = $D0) or (B1 = $D1) or
          (B1 = $D2) or (B1 = $D3)) and
         (B2 >= $80) and (B2 <= $BF) then
      begin
        Result := True;
        Exit;
      end;
      Inc(I);
    end;
  end
  else
  begin
    for I := 1 to Length(S) do
    begin
      B1 := Byte(S[I]);
      if ((B1 >= $C0) and (B1 <= $FF)) or
         (B1 = $A8) or (B1 = $B8) then
      begin
        Result := True;
        Exit;
      end;
    end;
  end;
end;

function TMainForm.DisplayUTF8(const S: AnsiString): string;
var
  W: WideString;
begin
  if Length(S) = 0 then
  begin
    Result := '';
    Exit;
  end;
  SetLength(W, MultiByteToWideChar(FSourceCodePage, 0, PAnsiChar(S),
    Length(S), nil, 0));
  if Length(W) > 0 then
    MultiByteToWideChar(FSourceCodePage, 0, PAnsiChar(S), Length(S),
      PWideChar(W), Length(W));
  Result := WideCharToString(PWideChar(W));
end;

function TMainForm.EncodeSourceText(const S: string): AnsiString;
var
  W: WideString;
  N: Integer;
begin
  W := WideString(S);
  if Length(W) = 0 then
  begin
    Result := '';
    Exit;
  end;
  N := WideCharToMultiByte(FSourceCodePage, 0, PWideChar(W), Length(W),
    nil, 0, nil, nil);
  SetLength(Result, N);
  if N > 0 then
    WideCharToMultiByte(FSourceCodePage, 0, PWideChar(W), Length(W),
      PAnsiChar(Result), N, nil, nil);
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
  { Accept spacing variations such as lcd . print ( ... ). }
  P := StartPos + 3;
  while (P <= Length(S)) and (S[P] <= ' ') do Inc(P);
  if (P > Length(S)) or (S[P] <> '.') then Exit;
  Inc(P);
  while (P <= Length(S)) and (S[P] <= ' ') do Inc(P);
  if (P + 4 > Length(S)) or
     (UpperCase(Copy(S, P, 5)) <> 'PRINT') then Exit;
  Inc(P, 5);
  while (P <= Length(S)) and (S[P] <= ' ') do Inc(P);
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
  InLineComment, InBlockComment, InQuoted: Boolean;
  QuoteChar: AnsiChar;
  Escaped: Boolean;
begin
  ClearItems;
  P := 1;
  InLineComment := False;
  InBlockComment := False;
  InQuoted := False;
  QuoteChar := #0;
  Escaped := False;

  while P <= Length(FSourceBytes) do
  begin
    { Ignore C++ line comments. }
    if InLineComment then
    begin
      if FSourceBytes[P] = #10 then
        InLineComment := False;
      Inc(P);
      Continue;
    end;

    { Ignore C-style block comments. }
    if InBlockComment then
    begin
      if (FSourceBytes[P] = '*') and
         (P < Length(FSourceBytes)) and
         (FSourceBytes[P + 1] = '/') then
      begin
        InBlockComment := False;
        Inc(P, 2);
      end
      else
        Inc(P);
      Continue;
    end;

    { Ignore ordinary string and character literals outside lcd.print. }
    if InQuoted then
    begin
      if Escaped then
        Escaped := False
      else if FSourceBytes[P] = '\\' then
        Escaped := True
      else if FSourceBytes[P] = QuoteChar then
        InQuoted := False;
      Inc(P);
      Continue;
    end;

    if (FSourceBytes[P] = '/') and (P < Length(FSourceBytes)) then
    begin
      if FSourceBytes[P + 1] = '/' then
      begin
        InLineComment := True;
        Inc(P, 2);
        Continue;
      end
      else if FSourceBytes[P + 1] = '*' then
      begin
        InBlockComment := True;
        Inc(P, 2);
        Continue;
      end;
    end;

    if (FSourceBytes[P] = '"') or (FSourceBytes[P] = '''') then
    begin
      InQuoted := True;
      QuoteChar := FSourceBytes[P];
      Escaped := False;
      Inc(P);
      Continue;
    end;

    { Search for lcd.print with optional spaces and any letter case. }
    if (P <= Length(FSourceBytes) - 2) and
       (LowerCase(Copy(FSourceBytes, P, 3)) = 'lcd') and
       ((P = 1) or not IsIdentifierChar(FSourceBytes[P - 1])) and
       ((P + 3 > Length(FSourceBytes)) or
        not IsIdentifierChar(FSourceBytes[P + 3])) then
    begin
      Expr := ParsePrintAt(FSourceBytes, P, E);
      if Expr <> '' then
      begin
        if HasCyrillic(Expr) then
          AddItem(Expr);
        P := E + 1;
        Continue;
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
    FSourceCodePage := DetectCodePage(FSourceBytes);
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
  Obj.EditedBytes := EncodeSourceText(EditMemo.Text);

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
