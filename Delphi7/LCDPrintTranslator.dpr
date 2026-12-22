program LCDPrintTranslator;

uses
  Forms,
  MainUnit in 'MainUnit.pas' {MainForm};

{$R *.res}

begin
  Application.Initialize;
  Application.Title := 'LCD Print Translator';
  Application.CreateForm(TMainForm, MainForm);
  Application.Run;
end.
