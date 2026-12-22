# Amethyst tweaks: power. Values are set in the plan that is active when you apply them, for "plugged in"
# only, so battery life of a laptop does not change. Core parking is never changed: hybrid Intel CPUs and
# Ryzen X3D CPUs with two chiplets depend on it.

@{ Id = 'power-plan-balanced'; Name = 'Use the Balanced plan'; Category = 'Power'; Tier = 'Recommended'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Activates Windows'' own Balanced plan.'
   Benefit = 'Same maximum clocks under load as the other plans, and idle cores rest. Best choice for most PCs.'; Drawback = 'None.'; Compat = 'All supported builds.'
   Requires = { if (-not (Test-AmPlanExists $script:AmPlanBalanced)) { 'this PC has no Balanced plan' } }
   Settings = @( (New-AmSet 'powerplan' 'active' $script:AmPlanBalanced) ) }

@{ Id = 'power-plan-high'; Name = 'Use the High performance plan'; Category = 'Power'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Activates Windows'' own High performance plan.'
   Benefit = 'The CPU keeps higher clocks between short bursts of work.'; Drawback = 'More heat, noise and power use. Usually no higher frame rate.'; Compat = 'Desktop PCs that have this plan. Not for Ryzen X3D CPUs with two chiplets or CPUs with efficiency cores.'
   When = @('desktop', 'not-dualx3d')
   Requires = { if ((Get-AmHardware).Cpu.Hybrid) { 'CPUs with performance and efficiency cores work best with the Balanced plan' } elseif (-not (Test-AmPlanExists $script:AmPlanHigh)) { 'this PC has no High performance plan' } }
   Settings = @( (New-AmSet 'powerplan' 'active' $script:AmPlanHigh) ) }

@{ Id = 'power-cpu-responsive'; Name = 'CPU speeds up sooner'; Category = 'Power'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Energy performance preference = 0 (performance) in the active plan, plugged in.'
   Benefit = 'The CPU reaches high clocks a little earlier after idle.'; Drawback = 'More power use at light load. The highest clock does not change.'; Compat = 'CPUs that control their own clocks (Intel 6th generation and later, Ryzen with CPPC).'
   When = @('physical'); SettingsFrom = { New-AmPowerSet 'Epp' 0 } }

@{ Id = 'power-pcie-full'; Name = 'PCI Express link power saving off'; Category = 'Power'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Link State Power Management = off in the active plan, plugged in.'
   Benefit = 'Can fix drives, network cards or capture cards that stutter or disconnect.'; Drawback = 'More power use at idle.'; Compat = 'Desktop PCs.'
   When = @('desktop', 'physical'); SettingsFrom = { New-AmPowerSet 'PciLink' 0 } }

@{ Id = 'power-no-sleep'; Name = 'Never sleep while plugged in'; Category = 'Power'; Tier = 'Advanced'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Sleep after = never in the active plan, plugged in. The display still turns off.'
   Benefit = 'Downloads and remote access are not interrupted.'; Drawback = 'The PC uses power all day when you leave it on.'; Compat = 'Desktop PCs.'
   When = @('desktop'); SettingsFrom = { New-AmPowerSet 'Sleep' 0 } }

@{ Id = 'power-display-10'; Name = 'Display off after 10 minutes'; Category = 'Power'; Tier = 'Safe'; Option = 'control'; Reversible = 'Yes'; Restart = 'None'
   Description = 'Turn off the display after 600 seconds in the active plan, plugged in.'
   Benefit = 'Saves power and protects OLED screens.'; Drawback = 'Preference only.'; Compat = 'All supported builds.'
   SettingsFrom = { New-AmPowerSet 'Display' 600 } }
