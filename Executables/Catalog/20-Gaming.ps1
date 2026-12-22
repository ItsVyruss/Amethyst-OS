# Amethyst tweaks: games and graphics.

@{ Id = 'game-mode-on'; Name = 'Turn on Game Mode'; Category = 'Gaming'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'The switch in Settings > Gaming > Game Mode (AutoGameModeEnabled = 1).'
   Benefit = 'Windows holds back update installs and notices while you play. Ryzen X3D CPUs with two chiplets need it to choose the right cores.'; Drawback = 'None known. Turn it off for one game if that game stutters.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\Software\Microsoft\GameBar' 'AutoGameModeEnabled' 1) ) }

@{ Id = 'game-recording-off'; Name = 'Turn off background game recording'; Category = 'Gaming'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'The capture switches of Game Bar (AppCaptureEnabled = 0, GameDVR_Enabled = 0).'
   Benefit = 'No video is encoded while you play.'; Drawback = 'Win+Alt+R and "record what happened" stop working. Other recorders keep working.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled' 0)
            (New-AmReg 'HKCU\System\GameConfigStore' 'GameDVR_Enabled' 0) ) }

@{ Id = 'game-vrr-windows'; Name = 'Variable refresh rate for windowed games'; Category = 'Gaming'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'The "Variable refresh rate" switch in Settings > Display > Graphics (VRROptimizeEnable = 1).'
   Benefit = 'Games that do not support G-SYNC / FreeSync themselves can use it.'; Drawback = 'Some monitors flicker with it.'; Compat = 'Needs a monitor and graphics card with variable refresh rate. No effect otherwise.'
   When = @('gpu'); Settings = @( (New-AmSet 'dxglobal' 'VRROptimizeEnable' '1') ) }

@{ Id = 'game-auto-hdr'; Name = 'Turn on Auto HDR'; Category = 'Gaming'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'The "Auto HDR" switch in Settings > Display > Graphics (AutoHDREnable = 1).'
   Benefit = 'Older games get a wider brightness range on an HDR monitor.'; Drawback = 'Costs a little graphics performance and changes how games look.'; Compat = 'Only has an effect while HDR is on.'
   When = @('gpu'); Settings = @( (New-AmSet 'dxglobal' 'AutoHDREnable' '1') ) }

@{ Id = 'game-no-audio-ducking'; Name = 'Do not lower game sound during calls'; Category = 'Gaming'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'SignOut'
   Description = 'Sound settings > Communications > "Do nothing" (UserDuckingPreference = 3).'
   Benefit = 'Your game stays at the same volume when someone talks in voice chat.'; Drawback = 'Calls may be harder to hear over loud games.'; Compat = 'All supported builds.'
   Reg = @( (New-AmReg 'HKCU\Software\Microsoft\Multimedia\Audio' 'UserDuckingPreference' 3) ) }
