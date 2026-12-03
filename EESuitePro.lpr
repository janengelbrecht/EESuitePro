{ ============================================================================
  EE-Suite Pro: Hardware, Analog, RF & PCB Engineering Suite
  Hovedprogram. Åbn EESuitePro.lpi i Lazarus og tryk F9.
  ============================================================================ }
program EESuitePro;

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  Interfaces, // LCL widgetset
  Forms, Math,
  uCore_UnitParser, uCore_ESeries, uCore_DSP, uCore_Export, uCore_WorstCase,
  uEngine_Mod1_FilterOpAmp,
  uEngine_Mod2_FieldSolver, uEngine_Mod2_PCBSI, uEngine_Mod2_Thermal,
  uEngine_Mod3_PDN, uEngine_Mod3_SMPS, uEngine_Mod3_Power,
  uEngine_Mod4_EMC, uEngine_Mod4_ESD, uEngine_Mod4_CondEMI, uEngine_Mod5_HV,
  uCore_CompDB, uUI_CompDB, uUI_Report,
  uEngine_Mod6_Match, uEngine_Mod6_Link,
  uEngine_Mod7_MixedSignal, uEngine_Mod8_Sensors, uEngine_Mod9_Discrete,
  uEngine_Mod10_DigitalIO, uEngine_Mod11_Battery,
  uEngine_Mod12_ControlPLL, uEngine_Tools,
  uUI_ModuleBase, uUI_Mod1_FilterOpAmp, uUI_Mod2_PCBSI, uUI_Mod3_PDNSMPS, uUI_Mod4_EMC, uUI_Mod5_HV, uUI_Mod6_RF,
  uUI_Mod7_MixedSignal, uUI_Mod8_Sensors, uUI_Mod9_Discrete,
  uUI_Mod10_DigitalIO, uUI_Mod11_Battery,
  uUI_Mod12_ControlPLL, uUI_Tools, uUI_Help,
  uMainForm;

{$R *.res}

begin
  RequireDerivedFormResource := False;  // formularer bygges i kode, ingen .lfm
  Application.Scaled := True;
  Application.Title := 'EE-Suite Pro';
  Application.Initialize;
  { Samme FPU-opførsel på Windows som på Linux/GTK: en ugyldig indtastning
    giver NaN/uendelig, som vises som '—' eller '∞', i stedet for en
    "Division by zero"-fejldialog. }
  SetExceptionMask([exInvalidOp, exDenormalized, exZeroDivide, exOverflow,
    exUnderflow, exPrecision]);
  Application.CreateForm(TMainForm, MainForm);
  Application.Run;
end.
