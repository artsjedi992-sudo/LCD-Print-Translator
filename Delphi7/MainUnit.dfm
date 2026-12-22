object MainForm: TMainForm
  Left = 190
  Top = 100
  Width = 1120
  Height = 720
  Caption = 'LCD Print Translator - Delphi 7'
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'MS Sans Serif'
  Font.Style = []
  OldCreateOrder = False
  Position = poScreenCenter
  PixelsPerInch = 96
  TextHeight = 13
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  object TopPanel: TPanel
    Left = 0
    Top = 0
    Width = 1112
    Height = 52
    Align = alTop
    TabOrder = 0
    object OpenButton: TButton
      Left = 12
      Top = 12
      Width = 120
      Height = 25
      Caption = 'Open Print.ino'
      TabOrder = 0
      OnClick = OpenClick
    end
    object SaveButton: TButton
      Left = 142
      Top = 12
      Width = 130
      Height = 25
      Caption = 'Save as...'
      Enabled = False
      TabOrder = 1
      OnClick = SaveClick
    end
    object CountLabel: TLabel
      Left = 290
      Top = 17
      Width = 360
      Height = 13
      Caption = 'Open a source file to extract LCD expressions'
    end
  end
  object ListView: TListView
    Left = 0
    Top = 52
    Width = 370
    Height = 634
    Align = alLeft
    Columns = <
      item
        Caption = '#'
        Width = 36
      end
      item
        Caption = 'Original LCD expression'
        Width = 310
      end>
    HideSelection = False
    ReadOnly = True
    RowSelect = True
    TabOrder = 1
    ViewStyle = vsReport
    OnSelectItem = ListSelectItem
  end
  object EditPanel: TPanel
    Left = 370
    Top = 52
    Width = 742
    Height = 634
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 2
    object OriginalLabel: TLabel
      Left = 12
      Top = 12
      Width = 130
      Height = 13
      Caption = 'Original expression (read-only)'
    end
    object OriginalMemo: TMemo
      Left = 12
      Top = 34
      Width = 718
      Height = 245
      Anchors = [akLeft, akTop, akRight]
      ReadOnly = True
      ScrollBars = ssBoth
      TabOrder = 0
      WordWrap = False
    end
    object EditLabel: TLabel
      Left = 12
      Top = 292
      Width = 230
      Height = 13
      Caption = 'Translated expression (editable)'
    end
    object EditMemo: TMemo
      Left = 12
      Top = 314
      Width = 718
      Height = 306
      Anchors = [akLeft, akTop, akRight, akBottom]
      ScrollBars = ssBoth
      TabOrder = 1
      WordWrap = False
      OnChange = EditChange
    end
  end
end
