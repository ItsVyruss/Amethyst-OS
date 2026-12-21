# Amethyst service/driver configuration (single source of truth).
# Used by Services.ps1 (apply), Backup.ps1 (offline-restore .reg) and Restore.ps1.
#
# Start values: 0 = Boot, 1 = System, 2 = Automatic, 3 = Manual, 4 = Disabled.
# Items missing on a given build/hardware are SKIPPED with a message, never treated as errors.
#
# REMOVED FROM THE PLAYBOOK ENTIRELY (do not re-add without VM testing on several builds):
#   PRM        - Platform Runtime Mechanism driver. Firmware runtime handlers are called through it
#                by ACPI; disabling it gives no performance gain and can break firmware/ACPI calls.
#   edgeupdate - kept as installed (since the 2026-12-05 audit): it updates the WebView2 runtime.

$AmServiceGroups = [ordered]@{

    # ---- Default (always applied) -------------------------------------------------------------
    # 4       = disabled by Amethyst.
    # 0/1/2/3 = Windows default. Services.ps1 only touches these when the service is currently Disabled
    #           (an earlier Amethyst build did that) and then prefers the start type recorded in
    #           Original\services.csv. A start type you chose yourself is never overwritten.
    # Defaults were read from Microsoft's component manifests of build 26300.
    'Default' = [ordered]@{
        # Disabled: telemetry
        'DiagTrack'               = 4  # Connected User Experiences and Telemetry (resident)
        'dmwappushservice'        = 4  # WAP push message routing (telemetry / MDM)
        'InventorySvc'            = 4  # Inventory and Compatibility Appraisal (24H2+, telemetry)
        'Telemetry'               = 4  # Intel(R) telemetry service (OEM, may not exist)
        'NvTelemetryContainer'    = 4  # NVIDIA telemetry (older drivers only)
        # Disabled: starts by itself, for a feature that is removed or not used on a home PC
        'MapsBroker'              = 4  # Downloaded Maps Manager (Maps app is removed)
        'WSAIFabricSvc'           = 4  # AI Fabric service (24H2+; Recall / Click to Do are off)
        'TrkWks'                  = 4  # Distributed Link Tracking Client (follows shortcuts across domain PCs)
        # Disabled: security
        'RemoteRegistry'          = 4  # Remote Registry (already disabled by Windows; enforced)
        'WebClient'               = 4  # WebDAV client (NTLM-relay attack surface; web drives stop working)

        # Windows default, v1.0.8: rated "Don't disable" by Microsoft
        # (learn.microsoft.com/windows/iot/iot-enterprise/optimize/services).
        'diagnosticshub.standardcollector.service' = 3  # Diagnostics Hub collector
        'diagsvc'                 = 3  # Diagnostic Execution Service
        'DPS'                     = 2  # Diagnostic Policy Service
        'WdiServiceHost'          = 3  # Diagnostic Service Host
        'WdiSystemHost'           = 3  # Diagnostic System Host
        'pla'                     = 3  # Performance Logs & Alerts
        'Wecsvc'                  = 3  # Windows Event Collector
        'WerSvc'                  = 3  # Windows Error Reporting (sending stays off by policy)
        'wmiApSrv'                = 3  # WMI Performance Adapter
        'DusmSvc'                 = 2  # Data Usage (data limits / metered networks)
        'Ndu'                     = 2  # Network Data Usage monitor driver (feeds DusmSvc)
        'DSSvc'                   = 3  # Data Sharing Service
        'svsvc'                   = 3  # Spot Verifier (file-system corruption checks)
        'fhsvc'                   = 3  # File History (backup)
        'WpnService'              = 2  # Push Notifications (disabling it hid Defender alerts too)
        'SysMain'                 = 2  # SysMain (its cache is standby memory: given back to apps on demand)

        # Windows default, v1.1.0: demand-start (nothing runs at idle, so disabling saved nothing), or
        # disabling broke a feature. The feature that broke is named.
        'PcaSvc'                  = 3  # Program Compatibility Assistant (fixes for old games and installers)
        'OneSyncSvc'              = 2  # Sync Host (account sync; still disabled by 'lean-background')
        'ShellHWDetection'        = 2  # Shell Hardware Detection (camera / card import, device pop-ups)
        'UCPD'                    = 2  # User Choice Protection (stops programs hijacking default apps)
        'lmhosts'                 = 3  # NetBIOS name lookup (older NAS boxes and printers)
        'QWAVE'                   = 3  # Audio / video streaming quality on home networks
        'lfsvc'                   = 3  # Geolocation (automatic time zone, Find my device)
        'WPCMonSvc'               = 3  # Parental Controls
        'SEMgrSvc'                = 3  # NFC / payments
        'wcncsvc'                 = 3  # Wi-Fi setup with the WPS button
        'WMPNetworkSvc'           = 3  # Media Player network sharing
        'wisvc'                   = 3  # Windows Insider Service
        'CloudBackupRestoreSvc'   = 3  # Windows Backup
        'TroubleshootingSvc'      = 3  # Recommended troubleshooting
        'wercplsupport'           = 3  # Problem Reports page
        'WalletService'           = 3  # Wallet
        'RetailDemo'              = 3  # Retail demo mode
        'MessagingService'        = 3  # Text message relay (template)
        'SmsRouter'               = 3  # SMS router
        'AssignedAccessManagerSvc'= 3  # Kiosk mode
        'autotimesvc'             = 3  # Cellular time
        'PeerDistSvc'             = 3  # BranchCache
        'CscService'              = 3  # Offline Files
        'NvContainerLocalSystem'  = 2  # NVIDIA app / overlay / driver settings
        # Drivers: idle at no cost.
        'GpuEnergyDrv'            = 2  # GPU energy use in Task Manager (absent on newer builds)
        'intelpmt'                = 0  # Intel Platform Monitoring Technology (boot driver)
        'kdnic'                   = 3  # Kernel debug network adapter
        'Beep'                    = 1  # System beep
        # Options removed in v1.1.0 ('advanced-drivers', 'advanced-services', 'advanced-sysmain'):
        'acpipagr'                = 3  # ACPI Processor Aggregator (thermal protection)
        'AcpiPmi'                 = 3  # ACPI Power Meter
        'acpitime'                = 3  # ACPI Wake Alarm (wake timers)
        'WmiAcpi'                 = 3  # Laptop hotkeys, battery, brightness
        'CompositeBus'            = 3  # Composite Bus Enumerator
        'umbus'                   = 3  # UMBus Enumerator
        'CldFlt'                  = 2  # Cloud Files filter (OneDrive / iCloud / Dropbox online-only files)
        'bam'                     = 1  # Background Activity Moderator
        'dam'                     = 1  # Desktop Activity Moderator (Modern Standby)
        'Themes'                  = 2  # Themes
        'BDESVC'                  = 3  # BitLocker
        'CloudIdSvc'              = 3  # Microsoft Cloud Identity (Microsoft-account sign-in)
    }

    # ---- Optional (unchecked since v1.1.0): "I don't print" -----------------------------------
    'NoPrinting' = [ordered]@{
        'Spooler'              = 4  # Print Spooler (spoolsv.exe, always running) - PRINTING/PDF PRINTER STOP WORKING
        'PrintNotify'          = 4  # Printer Extensions and Notifications
        'PrintWorkflowUserSvc' = 4  # Print Workflow (template; per-user instances handled too)
        'Fax'                  = 4  # Fax (not installed on every edition)
    }

    # ---- Optional (unchecked since v1.1.0): no search indexer ---------------------------------
    # SearchIndexer.exe + filter hosts: the largest optional idle consumer in a default install.
    # Start menu still finds apps and settings; file-content search and Outlook search get slow.
    'NoSearchIndex' = [ordered]@{
        'WSearch' = 4  # Windows Search (indexer)
    }

    # ---- Advanced: Connected Devices Platform. Removes CDPSvc + per-user CDPUserSvc processes.
    # Breaks Nearby Sharing, Phone Link, cross-device clipboard / resume, some Bluetooth pairing UX.
    'AdvancedCDP' = [ordered]@{
        'CDPSvc'     = 4  # Connected Devices Platform Service
        'CDPUserSvc' = 4  # Connected Devices Platform User Service (template; per-user instances handled too)
    }

    # ---- Advanced: no LAN file sharing or network discovery ('advanced-lan-sharing') ---------
    # This PC no longer shares files/printers and does not discover or announce itself on the LAN.
    # Internet, online games, Xbox networking (Teredo/IP Helper), SMB CLIENT access to NAS/other PCs
    # keep working. Network printers/DLNA devices are no longer auto-discovered.
    'NoLanSharing' = [ordered]@{
        'LanmanServer' = 4  # Server (SMB file/printer sharing FROM this PC; admin shares)
        'SSDPSRV'      = 4  # SSDP Discovery (UPnP device discovery)
        'upnphost'     = 4  # UPnP Device Host
        'FDResPub'     = 4  # Function Discovery Resource Publication (announces this PC)
        'fdPHost'      = 4  # Function Discovery Provider Host
        'lltdsvc'      = 4  # Link-Layer Topology Discovery Mapper (network map)
    }

    # ---- Advanced: no sensors ('advanced-system'; desktops) ---------------------------------
    # Breaks auto-rotate, adaptive brightness, presence detection on laptops/tablets.
    'NoSensors' = [ordered]@{
        'SensorService'     = 4  # Sensor Service
        'SensrSvc'          = 4  # Sensor Monitoring Service
        'SensorDataService' = 4  # Sensor Data Service
    }

    # ---- v1.0.8 Lean background (formerly the Lean Background add-on profile) ----------------
    # Ratings: Microsoft "Optimize services" (learn.microsoft.com/windows/iot/iot-enterprise/optimize/services).
    # Per-user services are disabled through their template (Microsoft: "Per-user services in Windows").
    # Recommended ('lean-background', checked): contacts / mail / calendar data. Their apps (People,
    # Mail/Calendar, Outlook) are removed by Amethyst. Lost: contacts in Share and search results.
    'LeanContacts' = [ordered]@{
        'PimIndexMaintenanceSvc' = 4  # Contact Data (template)
        'UnistoreSvc'            = 4  # User Data Storage (template)
        'UserDataSvc'            = 4  # User Data Access (template)
        'OneSyncSvc'             = 4  # Sync Host (template): syncs the mail, contacts and calendar data above
    }
    # Must run after 'Default' (services.yml order), which sets these back to the Windows default.
    # Opt-in ('lean-diagnostics'): troubleshooters, network "Diagnose", resource-exhaustion detection.
    'LeanDiagnostics' = [ordered]@{
        'DPS'            = 4  # Diagnostic Policy Service
        'WdiServiceHost' = 4  # Diagnostic Service Host
        'WdiSystemHost'  = 4  # Diagnostic System Host
    }
    # Opt-in ('lean-gamedvr'): Game Bar record / broadcast / screenshot.
    'LeanGameDVR' = [ordered]@{
        'BcastDVRUserService' = 4  # GameDVR and Broadcast User Service (template)
    }
    # Opt-in ('lean-clipboard'): Win+V history, pinned clips, clipboard sync. Plain copy/paste keeps working.
    'LeanClipboard' = [ordered]@{
        'cbdhsvc' = 4  # Clipboard User Service (template)
    }
    # Opt-in ('lean-whesvc'): local performance / power / thermal trace collection (no security role).
    'LeanWhesvc' = [ordered]@{
        'whesvc' = 4  # Windows Health and Optimized Experiences
    }
    # Opt-in ('lean-xbox'): Xbox app, Game Pass, Xbox sign-in in Store games, cloud saves, party chat,
    # IPv6 transition tunnels. XboxGipSvc and GameInputSvc are NOT touched (controllers keep working).
    'LeanXbox' = [ordered]@{
        'XblAuthManager' = 4  # Xbox Live Auth Manager
        'XblGameSave'    = 4  # Xbox Live Game Save
        'XboxNetApiSvc'  = 4  # Xbox Live Networking Service
        'iphlpsvc'       = 4  # IP Helper (Teredo / 6to4 / IP-HTTPS)
    }
}

# Safety rail: these are never modified, even if someone adds them to a list above.
# A service whose current Start value is 0 (boot-start driver) is also always refused.
$AmProtectedServices = @(
    'ACPI','disk','partmgr','volmgr','volmgrx','volsnap','mountmgr','Ntfs','FltMgr','fvevol','iorate',
    'storahci','stornvme','storvsc','pci','pcw','msisadrv','vdrvroot','CNG','ksecdd','ksecpkg','Wof',
    'EhStorClass','spaceport','Wdf01000','WdFilter','WinDefend','mpssvc','BFE','RpcSs','RpcEptMapper',
    'DcomLaunch','LSM','SamSs','ProfSvc','Winmgmt','EventLog','CryptSvc','TrustedInstaller','wuauserv',
    'UsoSvc','BrokerInfrastructure','StateRepository','AppXSvc','ClipSVC','CoreMessagingRegistrar',
    'SystemEventsBroker','TimeBrokerSvc','UserManager','gpsvc','KeyIso','VaultSvc','Netlogon','nsi',
    'Dhcp','Dnscache','NlaSvc','netprofm','Power','PlugPlay','Schedule','SENS',
    'Audiosrv','AudioEndpointBuilder','VSS','swprv','DeviceInstall','DevQueryBroker','TokenBroker',
    'WinHttpAutoProxySvc','bindflt','wcifs','luafv','condrv','Tcpip','afd','NDIS','tdx',
    'DoSvc','InstallService','WaaSMedicSvc','sppsvc','LicenseManager','camsvc','Appinfo','seclogon',
    'msiserver','vmbus','VMBusHID','hyperkbd','storflt','vmgid','HvHost','vmicheartbeat'
)
