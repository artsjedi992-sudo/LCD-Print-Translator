program LCDPrintTranslator;
{$mode objfpc}{$H+}
uses
  Interfaces, Forms, MainUnit;
begin
  RequireDerivedFormResource := False;
  Application.Initialize;
  Application.Title := 'LCD Print Translator';
  Application.CreateForm(TMainForm, MainForm);
  Application.Run;
end.
