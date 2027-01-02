; Empire of Kvass installer (Inno Setup 6)
; Picks recommended build/preset by GPU and writes settings.cfg only if missing.

#define AppName "Empire of Kvass"
#define AppVersion "1.0.0"
#define AppExeFp "EmpireOfKvass-ForwardPlus.exe"
#define AppExeGl "EmpireOfKvass-GLCompat.exe"
#define AppPublisher "Empire of Kvass"

[Setup]
AppId={{C7E6A9D2-7D3A-4F4C-A8F1-9D7B2F1A11C0}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher={#AppPublisher}
DefaultDirName={localappdata}\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
OutputDir=..\dist
OutputBaseFilename=EmpireOfKvass-Setup-{#AppVersion}
Compression=lzma2/max
SolidCompression=yes
ArchitecturesInstallIn64BitMode=x64compatible
WizardStyle=modern
UninstallDisplayName={#AppName}
SetupIconFile=..\assets\icon.ico

[Languages]
Name: "ru"; MessagesFile: "compiler:Languages\Russian.isl"

[Tasks]
Name: "desktopicon"; Description: "Создать значок на рабочем столе"; GroupDescription: "Дополнительно:"

[Files]
Source: "..\build\{#AppExeFp}"; DestDir: "{app}"; Flags: ignoreversion; Components: forward
Source: "..\build\{#AppExeGl}"; DestDir: "{app}"; Flags: ignoreversion; Components: glcompat
Source: "..\build\*.dll"; DestDir: "{app}"; Flags: ignoreversion skipifsourcedoesntexist; Components: forward glcompat
Source: "..\build\README.txt"; DestDir: "{app}"; Flags: ignoreversion skipifsourcedoesntexist; Components: forward glcompat

[Components]
Name: "forward"; Description: "Forward+ / Vulkan (для современных GPU)"; Types: full custom
Name: "glcompat"; Description: "GL Compatibility / OpenGL 3.3 + ANGLE (для старых GPU/ноутбуков)"; Types: full custom

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{code:GetLaunchExe}"; Parameters: "{code:GetLaunchArgs}"; IconFilename: "{code:GetLaunchExe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{code:GetLaunchExe}"; Parameters: "{code:GetLaunchArgs}"; IconFilename: "{code:GetLaunchExe}"; Tasks: desktopicon

[Run]
Filename: "{code:GetLaunchExe}"; Parameters: "{code:GetLaunchArgs}"; Description: "Запустить {#AppName}"; Flags: nowait postinstall skipifsilent

[Code]
var
  RecommendedBuild: string;
  RecommendedPreset: string;
  RecommendedVsync: string;
  DetectedGpu: string;

function HasForward: Boolean;
begin
  Result := FileExists(ExpandConstant('{app}\{#AppExeFp}'));
end;

function HasGl: Boolean;
begin
  Result := FileExists(ExpandConstant('{app}\{#AppExeGl}'));
end;

function LowerAscii(S: string): string;
var i: Integer; c: Char;
begin
  Result := S;
  for i := 1 to Length(Result) do begin
    c := Result[i];
    if (c >= 'A') and (c <= 'Z') then
      Result[i] := Chr(Ord(c) + 32);
  end;
end;

function ContainsText(const Hay, Needle: string): Boolean;
begin
  Result := Pos(LowerAscii(Needle), LowerAscii(Hay)) > 0;
end;

function GetGpuName: string;
var
  Q: string;
  Names: TArrayOfString;
  RC: Integer;
  i: Integer;
begin
  Result := '';
  Q := ExpandConstant('{tmp}\gpu.txt');
  RC := Exec('cmd.exe', '/c wmic path win32_VideoController get Name > "' + Q + '"', '', SW_HIDE, ewWaitUntilTerminated, i);
  if (RC = 0) and LoadStringsFromFile(Q, Names) then begin
    for i := 0 to GetArrayLength(Names) - 1 do begin
      if (Trim(Names[i]) <> '') and (Pos('Name', Names[i]) = 0) then begin
        Result := Trim(Names[i]);
        Exit;
      end;
    end;
  end;
end;

function IsOldGpu(const Gpu: string): Boolean;
begin
  Result := ContainsText(Gpu, 'HD Graphics 2') or ContainsText(Gpu, 'HD Graphics 3')
    or ContainsText(Gpu, 'HD Graphics 4') or ContainsText(Gpu, 'HD Graphics 5')
    or ContainsText(Gpu, 'UHD Graphics 6') or ContainsText(Gpu, 'Radeon(TM) HD')
    or ContainsText(Gpu, 'Radeon HD 7') or ContainsText(Gpu, 'Radeon HD 8')
    or ContainsText(Gpu, 'GeForce GT 6') or ContainsText(Gpu, 'GeForce GT 7')
    or ContainsText(Gpu, 'GeForce GTX 7') or ContainsText(Gpu, 'GeForce 8')
    or ContainsText(Gpu, 'GeForce 9');
end;

function IsStrongGpu(const Gpu: string): Boolean;
begin
  Result := ContainsText(Gpu, 'RTX') or ContainsText(Gpu, 'RX 6')
    or ContainsText(Gpu, 'RX 7') or ContainsText(Gpu, 'Arc A7')
    or ContainsText(Gpu, 'GTX 16') or ContainsText(Gpu, 'GTX 20');
end;

function HasVulkanRuntime: Boolean;
begin
  Result := FileExists(ExpandConstant('{sys}\vulkan-1.dll')) or FileExists(ExpandConstant('{win}\System32\vulkan-1.dll'));
end;

procedure DetectHardware;
begin
  DetectedGpu := GetGpuName();
  if DetectedGpu = '' then DetectedGpu := 'не определён';
  RecommendedVsync := 'false';
  if IsOldGpu(DetectedGpu) or (not HasVulkanRuntime()) then begin
    RecommendedBuild := 'glcompat';
    RecommendedPreset := 'low';
  end else if IsStrongGpu(DetectedGpu) then begin
    RecommendedBuild := 'forward';
    RecommendedPreset := 'high';
  end else begin
    RecommendedBuild := 'forward';
    RecommendedPreset := 'medium';
  end;
end;

function InitializeSetup(): Boolean;
begin
  DetectHardware();
  Result := True;
end;

function GetLaunchExe(Param: string): string;
var UseGl: Boolean;
begin
  UseGl := (RecommendedBuild = 'glcompat') and HasGl();
  if (not UseGl) and (not HasForward()) and HasGl() then UseGl := True;
  if UseGl then Result := ExpandConstant('{app}\{#AppExeGl}')
  else Result := ExpandConstant('{app}\{#AppExeFp}');
end;

function GetLaunchArgs(Param: string): string;
begin
  Result := '';
end;

procedure CurPageChanged(CurPageID: Integer);
var i: Integer; name: string;
begin
  if CurPageID = wpSelectComponents then begin
    for i := 0 to WizardForm.ComponentsList.Items.Count - 1 do begin
      name := LowerAscii(WizardForm.ComponentsList.ItemCaption[i]);
      if RecommendedBuild = 'glcompat' then
        WizardForm.ComponentsList.Checked[i] := Pos('gl', name) > 0
      else
        WizardForm.ComponentsList.Checked[i] := Pos('forward', name) > 0;
    end;
    { если не нашли по имени — оставляем оба }
    if (WizardForm.ComponentsList.Items.Count > 0) and (not WizardForm.ComponentsList.Checked[0]) and ((WizardForm.ComponentsList.Items.Count < 2) or (not WizardForm.ComponentsList.Checked[1])) then begin
      for i := 0 to WizardForm.ComponentsList.Items.Count - 1 do WizardForm.ComponentsList.Checked[i] := True;
    end;
  end;
  if CurPageID = wpReady then begin
    WizardForm.ReadyMemo.Lines.Add('');
    WizardForm.ReadyMemo.Lines.Add('Обнаружен GPU: ' + DetectedGpu);
    WizardForm.ReadyMemo.Lines.Add('Рекомендованный запуск: ' + RecommendedBuild + ', пресет: ' + RecommendedPreset);
  end;
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  CfgDir, CfgPath: string;
  Lines: TArrayOfString;
begin
  if CurStep <> ssPostInstall then Exit;
  CfgDir := ExpandConstant('{userappdata}\Godot\app_userdata\Empire of Kvass');
  CfgPath := CfgDir + '\settings.cfg';
  if FileExists(CfgPath) then Exit; { не перезаписываем настройки игрока }
  ForceDirectories(CfgDir);
  SetArrayLength(Lines, 6);
  Lines[0] := '[graphics]';
  Lines[1] := '';
  Lines[2] := 'preset="' + RecommendedPreset + '"';
  Lines[3] := 'vsync=' + RecommendedVsync;
  Lines[4] := 'fps_limit=0';
  Lines[5] := '';
  SaveStringsToFile(CfgPath, Lines, False);
end;
