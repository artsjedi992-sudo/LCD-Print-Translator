unit MainUnit;
{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, ExtCtrls, Dialogs;

type
  TTranslationItem = class
    OriginalExpr: string;
    EditExpr: TEdit;
    CountInfo: TLabel;
  end;

  TMainForm = class(TForm)
  private
    Header: TPanel;
    OpenButton: TButton;
    SaveButton: TButton;
    StatusLabel: TLabel;
    Scroll: TScrollBox;
    Items: TList;
    SourceFileName: string;
    procedure OpenButtonClick(Sender: TObject);
    procedure SaveButtonClick(Sender: TObject);
    procedure TranslationChanged(Sender: TObject);
    procedure ClearItems;
    procedure AddItem(const Expr: string);
    function ExtractLCDExpressions(const Source: string): TStringList;
    function ContainsCyrillic(const S: string): Boolean;
    function CountCharacters(const S: string): Integer;
    function ReplaceEvery(const Source, OldValue, NewValue: string): string;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

var
  MainForm: TMainForm;

implementation

constructor TMainForm.Create(AOwner: TComponent);
begin
  inherited CreateNew(AOwner, 1);
  Caption := 'LCD Print Translator';
  Width := 1180;
  Height := 780;
  Position := poScreenCenter;
  Font.Name := 'Segoe UI';
  Font.Size := 9;

  Items := TList.Create;

  Header := TPanel.Create(Self);
  Header.Parent := Self;
  Header.Align := alTop;
  Header.Height := 82;
  Header.BevelOuter := bvNone;

  OpenButton := TButton.Create(Self);
  OpenButton.Parent := Header;
  OpenButton.SetBounds(12, 12, 150, 34);
  OpenButton.Caption := 'Open Print.ino...';
  OpenButton.OnClick := @OpenButtonClick;

  SaveButton := TButton.Create(Self);
  SaveButton.Parent := Header;
  SaveButton.SetBounds(174, 12, 175, 34);
  SaveButton.Caption := 'Save translated copy...';
  SaveButton.Enabled := False;
  SaveButton.OnClick := @SaveButtonClick;

  StatusLabel := TLabel.Create(Self);
  StatusLabel.Parent := Header;
  StatusLabel.SetBounds(365, 17, 780, 42);
  StatusLabel.AutoSize := False;
  StatusLabel.Caption := 'Open Print.ino to extract unique Russian LCD print expressions.';

  Scroll := TScrollBox.Create(Self);
  Scroll.Parent := Self;
  Scroll.Align := alClient;
  Scroll.HorzScrollBar.Visible := True;
  Scroll.VertScrollBar.Tracking := True;
end;

destructor TMainForm.Destroy;
begin
  ClearItems;
  Items.Free;
  inherited Destroy;
end;

procedure TMainForm.ClearItems;
var
  I: Integer;
  Item: TTranslationItem;
begin
  for I := Items.Count - 1 downto 0 do
  begin
    Item := TTranslationItem(Items[I]);
    Item.Free;
  end;
  Items.Clear;
  while Scroll.ControlCount > 0 do
    Scroll.Controls[0].Free;
end;

function TMainForm.CountCharacters(const S: string): Integer;
var
  I: Integer;
  B: Byte;
begin
  Result := 0;
  for I := 1 to Length(S) do
  begin
    B := Ord(S[I]);
    if (B and $C0) <> $80 then Inc(Result);
  end;
end;

function TMainForm.ContainsCyrillic(const S: string): Boolean;
var
  I: Integer;
  B1, B2: Byte;
begin
  Result := False;
  I := 1;
  while I <= Length(S) do
  begin
    B1 := Ord(S[I]);
    if (I < Length(S)) then
    begin
      B2 := Ord(S[I + 1]);
      if ((B1 = $D0) and (B2 >= $80) and (B2 <= $BF)) or
         ((B1 = $D1) and (B2 >= $80) and (B2 <= $BF)) then
        Exit(True);
    end;
    Inc(I);
  end;
end;

function TMainForm.ExtractLCDExpressions(const Source: string): TStringList;
var
  I, J, StartPos, EndPos, NextPos, Depth: Integer;
  InString, Escaped, InLineComment, InBlockComment: Boolean;
  Expr: string;
  Seen: TStringList;
begin
  Result := TStringList.Create;
  Seen := TStringList.Create;
  try
    Seen.Sorted := True;
    Seen.Duplicates := dupIgnore;
    I := 1;
    InString := False;
    Escaped := False;
    InLineComment := False;
    InBlockComment := False;

    while I <= Length(Source) do
    begin
      if InLineComment then
      begin
        if Source[I] = #10 then InLineComment := False;
        Inc(I);
        Continue;
      end;

      if InBlockComment then
      begin
        if (Source[I] = '*') and (I < Length(Source)) and (Source[I + 1] = '/') then
        begin
          InBlockComment := False;
          Inc(I, 2);
        end
        else
          Inc(I);
        Continue;
      end;

      if InString then
      begin
        if Escaped then Escaped := False
        else if Source[I] = '\' then Escaped := True
        else if Source[I] = '"' then InString := False;
        Inc(I);
        Continue;
      end;

      if (Source[I] = '/') and (I < Length(Source)) then
      begin
        if Source[I + 1] = '/' then
        begin
          InLineComment := True;
          Inc(I, 2);
          Continue;
        end;
        if Source[I + 1] = '*' then
        begin
          InBlockComment := True;
          Inc(I, 2);
          Continue;
        end;
      end;

      if Source[I] = '"' then
      begin
        InString := True;
        Inc(I);
        Continue;
      end;

      if (I + 8 <= Length(Source)) and (Copy(Source, I, 9) = 'lcd.print') then
      begin
        StartPos := I;
        J := I + 9;
        while (J <= Length(Source)) and (Source[J] <= ' ') do Inc(J);
        if (J <= Length(Source)) and (Source[J] = '(') then
        begin
          Depth := 0;
          InString := False;
          Escaped := False;
          while J <= Length(Source) do
          begin
            if InString then
            begin
              if Escaped then Escaped := False
              else if Source[J] = '\' then Escaped := True
              else if Source[J] = '"' then InString := False;
            end
            else
            begin
              if Source[J] = '"' then InString := True
              else if Source[J] = '(' then Inc(Depth)
              else if Source[J] = ')' then
              begin
                Dec(Depth);
                if Depth = 0 then Break;
              end;
            end;
            Inc(J);
          end;

          if (J <= Length(Source)) and (Depth = 0) then
          begin
            EndPos := J;
            NextPos := J + 1;
            while (NextPos <= Length(Source)) and
              (Source[NextPos] in [#9, #10, #13, ' ']) do Inc(NextPos);
            if (NextPos <= Length(Source)) and (Source[NextPos] = ';') then
            begin
              EndPos := NextPos;
              I := NextPos + 1;
            end
            else
              I := J + 1;
            Expr := Copy(Source, StartPos, EndPos - StartPos + 1);
            if ContainsCyrillic(Expr) and (Seen.IndexOf(Expr) < 0) then
            begin
              Seen.Add(Expr);
              Result.Add(Expr);
            end;
            InString := False;
            Escaped := False;
            Continue;
          end;
        end;
      end;

      Inc(I);
    end;
  finally
    Seen.Free;
  end;
end;

procedure TMainForm.AddItem(const Expr: string);
var
  Item: TTranslationItem;
  Y: Integer;
  NumberLabel, OriginalLabel, TranslationLabel: TLabel;
  OriginalEdit: TEdit;
begin
  Item := TTranslationItem.Create;
  Item.OriginalExpr := Expr;
  Y := Items.Count * 78 + 8;

  NumberLabel := TLabel.Create(Scroll);
  NumberLabel.Parent := Scroll;
  NumberLabel.SetBounds(8, Y + 23, 28, 20);
  NumberLabel.Caption := IntToStr(Items.Count + 1) + '.';

  OriginalLabel := TLabel.Create(Scroll);
  OriginalLabel.Parent := Scroll;
  OriginalLabel.SetBounds(42, Y, 440, 18);
  OriginalLabel.Caption := 'Original Russian expression (read only)';

  TranslationLabel := TLabel.Create(Scroll);
  TranslationLabel.Parent := Scroll;
  TranslationLabel.SetBounds(492, Y, 440, 18);
  TranslationLabel.Caption := 'English expression (edit)';

  OriginalEdit := TEdit.Create(Scroll);
  OriginalEdit.Parent := Scroll;
  OriginalEdit.SetBounds(42, Y + 20, 440, 28);
  OriginalEdit.Text := Expr;
  OriginalEdit.ReadOnly := True;
  OriginalEdit.Hint := Expr;
  OriginalEdit.ShowHint := True;

  Item.EditExpr := TEdit.Create(Scroll);
  Item.EditExpr.Parent := Scroll;
  Item.EditExpr.SetBounds(492, Y + 20, 440, 28);
  Item.EditExpr.Text := Expr;
  Item.EditExpr.Tag := Items.Count;
  Item.EditExpr.OnChange := @TranslationChanged;

  Item.CountInfo := TLabel.Create(Scroll);
  Item.CountInfo.Parent := Scroll;
  Item.CountInfo.SetBounds(946, Y + 25, 205, 20);
  Item.CountInfo.Caption := IntToStr(CountCharacters(Expr)) + ' / ' +
    IntToStr(CountCharacters(Expr)) + ' chars';

  Items.Add(Item);
end;

procedure TMainForm.TranslationChanged(Sender: TObject);
var
  Item: TTranslationItem;
begin
  Item := TTranslationItem(Items[TEdit(Sender).Tag]);
  Item.CountInfo.Caption := IntToStr(CountCharacters(Item.OriginalExpr)) + ' / ' +
    IntToStr(CountCharacters(Item.EditExpr.Text)) + ' chars';
end;

procedure TMainForm.OpenButtonClick(Sender: TObject);
var
  Dialog: TOpenDialog;
  Source: TStringList;
  Expressions: TStringList;
  I: Integer;
begin
  Dialog := TOpenDialog.Create(Self);
  try
    Dialog.Title := 'Select Print.ino';
    Dialog.Filter := 'Arduino source (*.ino)|*.ino|Text files (*.txt)|*.txt|All files (*.*)|*.*';
    if not Dialog.Execute then Exit;

    Source := TStringList.Create;
    Expressions := nil;
    try
      Source.LoadFromFile(Dialog.FileName);
      Expressions := ExtractLCDExpressions(Source.Text);
      ClearItems;
      for I := 0 to Expressions.Count - 1 do
        AddItem(Expressions[I]);
      SourceFileName := Dialog.FileName;
      SaveButton.Enabled := Expressions.Count > 0;
      StatusLabel.Caption := ExtractFileName(SourceFileName) + ' — ' +
        IntToStr(Expressions.Count) + ' unique Russian expressions found.';
      if Expressions.Count = 0 then
        MessageDlg('No Russian lcd.print(...) expressions were found.',
          mtInformation, [mbOK], 0);
    finally
      Expressions.Free;
      Source.Free;
    end;
  except
    on E: Exception do
      MessageDlg('Error opening file: ' + E.Message, mtError, [mbOK], 0);
  end;
  Dialog.Free;
end;

function TMainForm.ReplaceEvery(const Source, OldValue, NewValue: string): string;
var
  P, SearchFrom: SizeInt;
begin
  if OldValue = '' then Exit(Source);
  Result := '';
  SearchFrom := 1;
  while SearchFrom <= Length(Source) do
  begin
    P := Pos(OldValue, Copy(Source, SearchFrom, MaxInt));
    if P = 0 then Break;
    Inc(P, SearchFrom - 1);
    Result := Result + Copy(Source, SearchFrom, P - SearchFrom) + NewValue;
    SearchFrom := P + Length(OldValue);
  end;
  Result := Result + Copy(Source, SearchFrom, MaxInt);
end;

procedure TMainForm.SaveButtonClick(Sender: TObject);
var
  Source, Output: TStringList;
  Dialog: TSaveDialog;
  I: Integer;
  Item: TTranslationItem;
  OutputText: string;
begin
  Source := TStringList.Create;
  Dialog := TSaveDialog.Create(Self);
  try
    Source.LoadFromFile(SourceFileName);
    OutputText := Source.Text;

    for I := 0 to Items.Count - 1 do
    begin
      Item := TTranslationItem(Items[I]);
      OutputText := ReplaceEvery(OutputText, Item.OriginalExpr, Item.EditExpr.Text);
    end;

    Dialog.Title := 'Save translated source as';
    Dialog.Filter := 'Arduino source (*.ino)|*.ino|Text files (*.txt)|*.txt|All files (*.*)|*.*';
    Dialog.FileName := ChangeFileExt(SourceFileName, '_EN.ino');
    if Dialog.Execute then
    begin
      Output := TStringList.Create;
      try
        Output.Text := OutputText;
        Output.SaveToFile(Dialog.FileName);
      finally
        Output.Free;
      end;
      MessageDlg('Translated copy saved:' + LineEnding + Dialog.FileName,
        mtInformation, [mbOK], 0);
    end;
  except
    on E: Exception do
      MessageDlg('Error saving file: ' + E.Message, mtError, [mbOK], 0);
  end;
  Dialog.Free;
  Source.Free;
end;

end.
