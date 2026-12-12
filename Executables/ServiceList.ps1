# Amethyst service/driver configuration (single source of truth).
# Used by Services.ps1 (apply), Backup.ps1 (offline-restore .reg) and Restore.ps1.
#
# Start values: 2 = Automatic, 3 = Manual, 4 = Disabled.
# Items missing on a given build/hardware are SKIPPED with a message, never treated as errors.
#
# REMOVED FROM THE PLAYBOOK ENTIRELY (do not re-add without VM testing on several builds):
#   PRM        - Platform Runtime Mechanism driver. Firmware runtime handlers are called through it
#                by ACPI; disabling it gives no performance gain and can break firmware/ACPI calls.
#   edgeupdate - kept as installed (since the 2026-12-05 audit): it updates the WebView2 runtime.

$AmServiceGroups = [ordered]@{

    # ---- Default: user-mode services and harmless kernel components -------------------------
    'Default' = [ordered]@{
        # v1.0.8 RAM/process audit: services that Microsoft rates "Don't disable" in its service
        # guidance (learn.microsoft.com/windows/iot/iot-enterprise/optimize/services) are set BACK to
        # their Windows defaults. Most are Manual (start on demand, then exit), so disabling them saved
        # no idle RAM and only removed functionality (File History, file-system spot fixes, error and
        # diagnostic handling, data limits). DPS + WdiServiceHost + WdiSystemHost can still be turned
        # off with the 'Lean Background' add-on profile (diagnostics option), which is reversible.
        'diagnosticshub.standardcollector.service' = 3  # Diagnostics Hub collector (Windows default: Manual)
        'DiagTrack'               = 4  # Connected User Experiences and Telemetry
        'dmwappushservice'        = 4  # WAP push message routing (telemetry)
        'diagsvc'                 = 3  # Diagnostic Execution Service (Windows default: Manual)
        'DPS'                     = 2  # Diagnostic Policy Service (Windows default: Automatic)
        'WdiServiceHost'          = 3  # Diagnostic Service Host (Windows default: Manual)
        'WdiSystemHost'           = 3  # Diagnostic System Host (Windows default: Manual)
        'TroubleshootingSvc'      = 4  # Recommended Troubleshooting
        'PcaSvc'                  = 4  # Program Compatibility Assistant
        'pla'                     = 3  # Performance Logs & Alerts (Windows default: Manual)
        'Wecsvc'                  = 3  # Windows Event Collector (Windows default: Manual)
        'wercplsupport'           = 4  # Problem Reports control panel
        'WerSvc'                  = 3  # Windows Error Reporting (Windows default: Manual; sending stays off by policy)
        'wmiApSrv'                = 3  # WMI Performance Adapter (Windows default: Manual)
        'DusmSvc'                 = 2  # Data Usage (Windows default: Automatic; data limits / metered networks)
        'Ndu'                     = 2  # Network Data Usage monitor driver (Windows default: Automatic; feeds DusmSvc)
        'DSSvc'                   = 3  # Data Sharing Service (Windows default: Manual)
        'svsvc'                   = 3  # Spot Verifier (Windows default: Manual; file-system corruption checks)
        # SysMain is set BACK to its Windows default (Automatic). Its cache lives in *standby*
        # memory, which is handed to applications instantly on demand, so disabling it does not
        # lower usable RAM - it only makes app/game launches slower. Opt-out: 'AdvancedSysMain'.
        'SysMain'                 = 2  # Superfetch/SysMain (Windows default)
        'TrkWks'                  = 4  # Distributed Link Tracking Client (NTFS link tracking across domain PCs; auto-start, idle)
        'InventorySvc'            = 4  # Inventory and Compatibility Appraisal (24H2+, telemetry/appraiser)
        'WalletService'           = 4  # Wallet (payments; no UI on Windows 11)
        'RetailDemo'              = 4  # Retail Demo mode
        'MessagingService'        = 4  # Text messaging relay (template; per-user instances handled too)
        # SensorService moved to the opt-in 'NoSensors' group (it breaks auto-rotate/brightness on laptops).
        'lfsvc'                   = 4  # Geolocation
        'MapsBroker'              = 4  # Downloaded Maps Manager
        'lmhosts'                 = 4  # TCP/IP NetBIOS Helper
        'QWAVE'                   = 4  # Quality Windows Audio Video Experience
        'ShellHWDetection'        = 4  # Shell Hardware Detection (AutoPlay)
        'WPCMonSvc'               = 4  # Parental Controls
        'fhsvc'                   = 3  # File History (Windows default: Manual; backup feature, only runs when enabled)
        'SEMgrSvc'                = 4  # Payments and NFC/SE Manager
        'wisvc'                   = 4  # Windows Insider Service
        'OneSyncSvc'              = 4  # Sync Host (template; per-user instances handled too)
        'WpnService'              = 2  # Windows Push Notifications: set back to Automatic (Windows default). Disabling it
                                       # (with ToastEnabled = 0) hid all notifications incl. Defender alerts (2026-12-05 audit).
        'CloudBackupRestoreSvc'   = 4  # Cloud Backup and Restore (24H2+ only)
        'WSAIFabricSvc'           = 4  # AI Fabric service (24H2+ only)
        'UCPD'                    = 4  # User Choice Protection Driver (lets default-browser/taskbar settings be written)
        'GpuEnergyDrv'            = 4  # GPU energy estimation driver
        'intelpmt'                = 4  # Intel Platform Monitoring Technology (Intel only)
        'kdnic'                   = 4  # Kernel Debug network adapter
        'Beep'                    = 4  # Legacy beep driver
        'Telemetry'               = 4  # Intel(R) telemetry service (OEM, may not exist)
        'NvTelemetryContainer'    = 4  # NVIDIA telemetry (older drivers only)
        'NvContainerLocalSystem'  = 4  # NVIDIA LocalSystem container (NVIDIA app/overlay features stop working)
        # v1.0.5 additions - all are trigger/manual services for features a home/gaming PC does not use.
        'WMPNetworkSvc'           = 4  # Windows Media Player network sharing
        'RemoteRegistry'          = 4  # Remote Registry (already disabled by Windows; enforced, security)
        'AssignedAccessManagerSvc'= 4  # Kiosk / assigned access
        'autotimesvc'             = 4  # Cellular time (mobile-broadband time sync)
        'PeerDistSvc'             = 4  # BranchCache (enterprise WAN caching)
        'CscService'              = 4  # Offline Files (Pro/Enterprise folder redirection caching)
        'WebClient'               = 4  # WebDAV client (also an NTLM-relay attack surface)
        'wcncsvc'                 = 4  # Windows Connect Now (WPS push-button setup)
        'SmsRouter'               = 4  # SMS router (Phone Link messaging)
    }

    # ---- Recommended (checked by default): "I don't print" --------------------------------------
    'NoPrinting' = [ordered]@{
        'Spooler'              = 4  # Print Spooler (spoolsv.exe, always running) - PRINTING/PDF PRINTER STOP WORKING
        'PrintNotify'          = 4  # Printer Extensions and Notifications
        'PrintWorkflowUserSvc' = 4  # Print Workflow (template; per-user instances handled too)
        'Fax'                  = 4  # Fax (not installed on every edition)
    }

    # ---- Recommended (checked by default): no search indexer ---------------------------------
    # SearchIndexer.exe + filter hosts: the largest optional idle consumer in a default install.
    # Start menu still finds apps and settings; file-content search and Outlook search get slow.
    'NoSearchIndex' = [ordered]@{
        'WSearch' = 4  # Windows Search (indexer)
    }

    # ---- Advanced: disable SysMain (see Default note above) ---------------------------------
    'AdvancedSysMain' = [ordered]@{
        'SysMain' = 4
    }

    # ---- Advanced: Connected Devices Platform. Removes CDPSvc + per-user CDPUserSvc processes.
    # Breaks Nearby Sharing, Phone Link, cross-device clipboard / resume, some Bluetooth pairing UX.
    'AdvancedCDP' = [ordered]@{
        'CDPSvc'     = 4  # Connected Devices Platform Service
        'CDPUserSvc' = 4  # Connected Devices Platform User Service (template; per-user instances handled too)
    }

    # ---- Opt-in: low-level drivers. Moved out of the default because they touch ACPI, bus
    # enumeration and filesystem filters. Disabling them is the most likely cause of
    # missing devices, broken laptop power/brightness, or boot problems on real hardware.
    'AdvancedDrivers' = [ordered]@{
        'acpipagr'     = 4  # ACPI Processor Aggregator (platform-directed core idling / thermal)
        'AcpiPmi'      = 4  # ACPI Power Meter
        'acpitime'     = 4  # ACPI Wake Alarm (wake timers)
        'WmiAcpi'      = 4  # WMI-ACPI mapper (laptop hotkeys, battery, brightness)
        'CompositeBus' = 4  # Composite Bus Enumerator
        'umbus'        = 4  # UMBus Root Bus Enumerator
        'CldFlt'       = 4  # Cloud Files mini-filter (OneDrive placeholders become unreadable)
        'bam'          = 4  # Background Activity Moderator (system-start driver)
        'dam'          = 4  # Desktop Activity Moderator (system-start driver)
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

    # ---- Opt-in: services with user-visible side effects ------------------------------------
    'AdvancedServices' = [ordered]@{
        'Themes'     = 4  # Themes (visual styles; Windows 11 shell looks/behaves degraded)
        'BDESVC'     = 4  # BitLocker (DO NOT use on BitLocker/Device-Encryption systems)
        'CloudIdSvc' = 4  # Microsoft Cloud Identity Service (Microsoft-account features)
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
    }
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
