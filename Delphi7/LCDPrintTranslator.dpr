program LCDPrintTranslator;

uses
  Forms,
  MainUnit in 'MainUnit.pas' {MainForm};


begin
  Application.Initialize;
  Application.Title := 'LCD Print Translator';
  Application.CreateForm(TMainForm, MainForm);
  Application.Run;
end.
