; The setup program, for Inno Setup 7. From the folder of the project, after
; `flutter build windows --release`:
;   ISCC /DAppVersion=2.0.0 installer\setup.iss
;
; It is also what the app downloads to update itself (update_service.dart), and
; what version 1 of the program finds as its update: that one puts this file in
; the place of its own exe and starts it.

#define App "TikTok İndirici"
#define Exe "TikTokIndirici.exe"
; In %LOCALAPPDATA%, see settings_store.dart. Another one to try the uninstaller
; without losing your own settings.
#ifndef DataFolder
  #define DataFolder "TikTok Indirici"
#endif
#ifndef Packing
  #define Packing "lzma2/max"
#endif

[Setup]
; Says to Windows that a later version is the same program. Never change it.
AppId={{6A0E6C0B-6C0D-4C0F-9B5E-2B1B7C1D7A52}
AppName={#App}
AppVersion={#AppVersion}
AppVerName={#App} {#AppVersion}
AppPublisher=mehmettevfikcetin
AppPublisherURL=https://github.com/mehmettevfikcetin/TikTok-Bulk-Downloader
VersionInfoVersion={#AppVersion}
SourceDir=..
OutputDir=build\installer
OutputBaseFilename=TikTokIndirici-Kurulum-v{#AppVersion}
SetupIconFile=windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#Exe}
UninstallDisplayName={#App}
; Dark where Windows is.
WizardStyle=modern dynamic
; Only for this user: no question for the administrator, neither now nor for
; updates.
PrivilegesRequired=lowest
DefaultDirName={localappdata}\Programs\TikTok Indirici
DisableDirPage=yes
DisableProgramGroupPage=yes
; There is one thing to choose, and "Install" is on that page.
DisableReadyPage=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763
Compression={#Packing}
SolidCompression=yes
ShowLanguageDialog=no
CloseApplications=no

[Languages]
Name: "tr"; MessagesFile: "compiler:Languages\Turkish.isl"
Name: "en"; MessagesFile: "compiler:Default.isl"

[Messages]
; Those of Inno Setup name a button that is not there, and say that it is still
; being completed when it is done.
tr.SelectTasksLabel2=[name] bu kullanıcı için kurulacak. Devam etmek için Kur'a tıklayın.
en.SelectTasksLabel2=[name] will be installed for this user. Click Install to continue.
tr.FinishedHeadingLabel=[name] kuruldu
en.FinishedHeadingLabel=[name] is installed
tr.FinishedLabel=Başlat menüsünden de açabilirsiniz.
en.FinishedLabel=You can also open it from the Start menu.

[CustomMessages]
tr.StillRunning=TikTok İndirici açık. Kapatıp yeniden deneyin.
en.StillRunning=TikTok İndirici is open. Close it and try again.
tr.DeleteData=Ayarlar, TikTok girişi ve liste de silinsin mi? İndirdiğiniz videolara dokunulmaz.
en.DeleteData=Delete the settings, the TikTok login and the list as well? Your videos are not touched.

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"

[InstallDelete]
; Files that the new version does not have any more.
Type: filesandordirs; Name: "{app}\backend"
Type: filesandordirs; Name: "{app}\data"

[Files]
Source: "build\windows\x64\runner\Release\*"; DestDir: "{app}"; Excludes: "__pycache__"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{autoprograms}\{#App}"; Filename: "{app}\{#Exe}"
Name: "{autodesktop}\{#App}"; Filename: "{app}\{#Exe}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#Exe}"; Description: "{cm:LaunchProgram,{#App}}"; Flags: nowait postinstall skipifsilent
; After an update that the user has started in the app.
Filename: "{app}\{#Exe}"; Flags: nowait skipifnotsilent

[UninstallDelete]
; Python and yt-dlp may have added to it.
Type: filesandordirs; Name: "{app}\backend"

[Code]
const
  // Held by the app as long as it runs; see desktop.cpp.
  Running = 'TikTokIndirici.Running';
  // The name of version 1, whose update puts this setup in its place.
  OldProgram = 'tiktok_downloader';

var
  Installed: Boolean;

// The app closes itself for an update, which takes a moment.
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Tries: Integer;
begin
  Tries := 0;
  while CheckForMutexes(Running) and (Tries < 40) do
  begin
    Sleep(250);
    Tries := Tries + 1;
  end;
  if CheckForMutexes(Running) then
    Result := CustomMessage('StillRunning')
  else
    // Its download process ends right after it.
    Sleep(500);
end;

procedure CurPageChanged(CurPageID: Integer);
begin
  if CurPageID = wpSelectTasks then
    WizardForm.NextButton.Caption := SetupMessage(msgButtonInstall);
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
    Installed := True;
end;

// Whoever opened the old program by its icon would open this setup again and
// again. A program cannot delete itself, so that is left to one that waits a
// moment.
procedure DeinitializeSetup;
var
  Me: String;
  ResultCode: Integer;
begin
  Me := ExpandConstant('{srcexe}');
  if Installed and (Pos(OldProgram, Lowercase(ExtractFileName(Me))) = 1) then
    Exec(ExpandConstant('{cmd}'), '/c ping -n 4 127.0.0.1 >nul & del "' + Me + '"',
      '', SW_HIDE, ewNoWait, ResultCode);
end;

function InitializeUninstall: Boolean;
begin
  Result := not CheckForMutexes(Running);
  if not Result then
    MsgBox(CustomMessage('StillRunning'), mbInformation, MB_OK);
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if (CurUninstallStep = usPostUninstall) and not UninstallSilent then
    if MsgBox(CustomMessage('DeleteData'), mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES then
    begin
      DelTree(ExpandConstant('{localappdata}\{#DataFolder}'), True, True, True);
      RegDeleteKeyIncludingSubkeys(HKEY_CURRENT_USER, 'Software\TikTokIndirici');
    end;
end;
