# =============================================================================
# Shell functions
# Core functions available on every Windows machine. refresh() is named
# differently from cls because cls is a built-in PowerShell alias for Clear-Host.
# =============================================================================

# mkcd: create a directory and cd into it in one step
function mkcd {
    param([string]$path)
    New-Item -ItemType Directory -Path $path -Force | Out-Null
    Set-Location $path
}

# welcome: the banner shown when a shell starts and after refresh. plain text with labels so it
# reads the same in every terminal; normal (not bright) ansi colours because the high contrast
# palette makes the bright variants paler. Write-Host's Cyan and Green are the bright ones.
# DOTFILES_NO_BANNER=1 turns it off.
function welcome {
    if ($env:DOTFILES_NO_BANNER) { return }
    $e = [char]27
    if ($IsWindows) {
        $nt = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
        # ProductName still says Windows 10 on Windows 11, so the build number decides
        $os = if ([int]$nt.CurrentBuild -ge 22000) { 'Windows 11' } else { 'Windows 10' }
        $edition = @{ Professional = 'Pro'; Core = 'Home'; Enterprise = 'Enterprise'; Education = 'Education' }[$nt.EditionID]
        if ($edition) { $os = "$os $edition" }
    } else {
        # pwsh on macOS or Linux has no registry to read the edition from
        $os = if ($IsMacOS) { 'macOS' } else { 'Linux' }
    }
    Write-Host ""
    Write-Host "─ $e[1;36mWelcome back, Isaac$e[0m ───────────────────────"
    Write-Host "  Machine   $e[0;32m$([Environment]::MachineName), $os$e[0m"
    Write-Host "  Shell     $e[0;35mPowerShell $($PSVersionTable.PSVersion.Major).$($PSVersionTable.PSVersion.Minor)$e[0m"
    Write-Host "  Session   $e[1;33m$(Get-Date -Format 'ddd dd MMM yyyy, HH:mm')$e[0m"
    Write-Host "─────────────────────────────────────────────"
    Write-Host ""
}

# refresh: hard-clear the terminal and reprint the welcome banner.
# named refresh because cls is a built-in PS alias for Clear-Host.
# [System.Console]::Clear() clears the scrollback buffer; Clear-Host only clears the visible area.
function refresh {
    [System.Console]::Clear()
    welcome
}

# sysinfo: the full system summary (os, cpu, gpu, memory, disk) on demand, kept out of the
# banner because it is slower than a new tab should be
function sysinfo {
    if (Get-Command fastfetch -ErrorAction SilentlyContinue) { fastfetch }
    else { Write-Host "fastfetch is not installed: winget install --id Fastfetch-cli.Fastfetch --exact" }
}

# games: a menu of six terminal games (2048, Snake, Blocks, Meteors, Word, Typing test). arrows to choose,
# Enter to play, Q or Esc to leave any game
function games {
    python "$env:DOTFILES\scripts\games.py" @args
}

# transcribe: speech in audio or video files to a .txt and an .srt beside each one, on this machine.
# transcribe --help lists the options.
function transcribe {
    python "$env:DOTFILES\scripts\transcribe.py" @args
}

# dot: pull the latest dotfiles and apply the Windows profile. a $PROFILE that is a one-line
# pointer dot-sourcing the repo's loader already follows the pull, so it is left as it is rather
# than overwritten with a full copy
function dot {
    $dotfilesPath = if ($env:DOTFILES) { $env:DOTFILES } else { "$HOME\dev\github\repos\dotfiles\shell" }
    Write-Host "Pulling latest dotfiles..." -ForegroundColor Cyan
    git -C $dotfilesPath pull
    $loader = Join-Path $dotfilesPath 'windows\Microsoft.PowerShell_profile.ps1'
    $isPointer = (Test-Path $PROFILE) -and (Select-String -Path $PROFILE -SimpleMatch -Pattern $loader -Quiet)
    if (-not $isPointer) {
        Write-Host "Applying Windows profile..." -ForegroundColor Cyan
        Copy-Item $loader $PROFILE -Force
    }
    Import-ProfileGlobal
    Write-Host "Done - dotfiles are up to date" -ForegroundColor Green
}


# List-Cmds: the live, raw counterpart to cmds() below. cmds() is a curated, hand-written
# cheat-sheet, this instead dumps every alias, function and PATH executable actually loaded
# right now, useful for checking what is really active rather than what the docs claim.
function List-Cmds {
  Write-Output "=== Aliases ==="
  Get-Alias | Format-Table -AutoSize
  Write-Output ""
  Write-Output "=== Functions ==="
  Get-Command -CommandType Function | Select-Object -Property Name
  Write-Output ""
  Write-Output "=== Executables in PATH (unique) ==="
  Get-Command -CommandType Application | Select-Object -ExpandProperty Source | Sort-Object -Unique
  Write-Output ""
  Write-Output "Inspect a command's details: Get-Command <name> -All"
}
Set-Alias lc List-Cmds

function _cmdsBody {
    ""
    "`e[36m=== Custom commands (type cmds to see this again, q to exit) ===`e[0m"
    "  `e[35mmagenta = category`e[0m   `e[36mcyan = commands`e[0m   `e[37mwhite = descriptions`e[0m"
    ""

    "`e[35mNAVIGATION`e[0m"
    "`e[36m  dev / downloads`e[0m"
    ""

    "`e[35mGIT`e[0m"
    "  `e[36mgs / ga / gaa / gcmt / gpsh / gcp / gpul`e[0m`e[37m   status/add/commit/push/pull`e[0m"
    "  `e[36mglog / gco / gcb / gb / gd`e[0m`e[37m           log/checkout/branch/diff`e[0m"
    "  `e[36mgundo / gbd / gclean`e[0m`e[37m                 undo/delete branch/clean`e[0m"
    "  `e[36mgclean-branches`e[0m`e[37m                      delete every local branch already merged into main`e[0m"
    "  `e[36mautomerge`e[0m`e[37m                            squash auto-merge the current PR and delete the branch`e[0m"
    ""

    "`e[35mREPOS`e[0m"
    "  `e[36mpull-all`e[0m`e[37m      pull all repos in ~\dev\github\repos`e[0m"
    "  `e[36mrepo-status`e[0m`e[37m   show branch and clean/dirty state for every repo`e[0m"
    ""

    "`e[35mSYSTEM`e[0m"
    "  `e[36mupdate`e[0m`e[37m          list everything out of date, then upgrade all after a yes`e[0m"
    "  `e[36msysinfo`e[0m`e[37m         full system summary: os, cpu, gpu, memory, disk`e[0m"
    "  `e[36mcopyout`e[0m`e[37m         run a command, show its output and copy all of it to the clipboard`e[0m"
    "  `e[36mlogrun`e[0m`e[37m          run a command and save its output to ~\logs\<date>-<command>.log`e[0m"
    "  `e[36mgames`e[0m`e[37m           six terminal games, from 2048 to Meteors (Q or Esc leaves)`e[0m"
    "  `e[36mtranscribe`e[0m`e[37m      speech in audio or video to a .txt and .srt, on this machine`e[0m"
    "  `e[36mll / la`e[0m`e[37m         Get-ChildItem -Force (table / list)`e[0m"
    "  `e[36mmkcd`e[0m`e[37m            mkdir + cd in one step`e[0m"
    "  `e[36mrefresh`e[0m`e[37m         hard-clear terminal and reprint welcome banner`e[0m"
    "  `e[36mEdit-Profile`e[0m`e[37m    open profile in VS Code`e[0m"
    "  `e[36mReload-Profile`e[0m`e[37m  hard-clear the terminal then reload profile in current session`e[0m"
    "  `e[36mdot`e[0m`e[37m             pull latest dotfiles and apply them`e[0m"
    "  `e[36mcmds`e[0m`e[37m            show this command reference (q to exit)`e[0m"
    "  `e[36mlc / List-Cmds`e[0m`e[37m  dump every alias, function and PATH executable actually loaded`e[0m"
    ""

    "`e[35mUTILITIES`e[0m"
    "  `e[36mserve`e[0m`e[37m         python -m http.server 8080`e[0m"
    "  `e[36mpubip / myip`e[0m`e[37m  public IP shortcuts`e[0m"
    "  `e[36mweather`e[0m`e[37m       terminal weather from wttr.in`e[0m"
    "  `e[36mduh`e[0m`e[37m           disk usage sorted by size`e[0m"
    "  `e[36mpsgrep`e[0m`e[37m        search running processes by name`e[0m"
    "  `e[36mbattery`e[0m`e[37m       charge percentage and health`e[0m"
    "  `e[36mtermtheme`e[0m`e[37m     every terminal on one theme, auto, default or follow zt`e[0m"
    "  `e[36mplease`e[0m`e[37m        rerun the last command elevated`e[0m"
    "  `e[36mcheat`e[0m`e[37m         instant command cheatsheet from cheat.sh`e[0m"
    "  `e[36mzipf`e[0m`e[37m          zip a file or folder into a same-named .zip`e[0m"
    ""

    "`e[35mQUICK LAUNCHERS`e[0m"
    "  `e[36mgoogle / gh-search / so / mdn`e[0m`e[37m   open a browser search on that site`e[0m"
    "  `e[36mnpmjs / pypi / crates / godocs`e[0m`e[37m  jump to a package's page`e[0m"
    "  `e[36mpackagist / rubygems / nugetpkg / hexpm`e[0m`e[37m jump to a package's page`e[0m"
    "  `e[36mmvnrepo / dockerhub`e[0m`e[37m             search a package registry`e[0m"
    "  `e[36mcaniuse / regex101 / translate`e[0m`e[37m  open the tool directly`e[0m"
    "  `e[36mleetcode / neetcode / codeforces`e[0m`e[37m jump to a problem or profile`e[0m"
    "  `e[36mmaps / yt / wiki`e[0m`e[37m                open a browser search on that site`e[0m"
    "  `e[36mvt / shodan / cve`e[0m`e[37m               security lookups`e[0m"
    "  `e[36marchive / bundlephobia`e[0m`e[37m          Wayback Machine / npm bundle size`e[0m"
    ""

    "`e[35mCOMMUNITY TOOLS`e[0m"
    "  `e[36mextract`e[0m`e[37m           unpack any archive (zip, tar, 7z...)`e[0m"
    "  `e[36mtargz / gz`e[0m`e[37m        create .tar.gz / show compression ratio`e[0m"
    "  `e[36mdataurl`e[0m`e[37m           encode a file as a base64 data URL`e[0m"
    "  `e[36menvup`e[0m`e[37m             load a .env file into the current session`e[0m"
    "  `e[36mdigga`e[0m`e[37m             show all DNS records for a domain`e[0m"
    "  `e[36mdns-flush`e[0m`e[37m         ipconfig /flushdns`e[0m"
    "  `e[36mclipcopy / paste`e[0m`e[37m  Set-Clipboard / Get-Clipboard`e[0m"
    "  `e[36mchange-extension`e[0m`e[37m  batch rename extensions`e[0m"
    "  `e[36mGET / POST / PUT / DELETE / HEAD`e[0m`e[37m   Invoke-RestMethod HTTP shortcuts`e[0m"
    ""

    "`e[35mWINGET / CHOCOLATEY`e[0m"
    "  `e[36mwgup / wgins / wgrm / wgsearch / wgls / wginfo`e[0m`e[37m   winget`e[0m"
    "  `e[36mwgimport / wgexport`e[0m`e[37m   winget package import/export`e[0m"
    "  `e[36mchocoins / chocolist / chocoup / chocoinfo`e[0m`e[37m   Chocolatey`e[0m"
    ""

    "`e[35mSSH`e[0m"
    "  `e[36mnode1-4`e[0m`e[37m   ssh node1/node2/node3/node4 (cluster shortcuts)`e[0m"
    "  `e[36msshconf`e[0m`e[37m   open ~/.ssh/config in VS Code`e[0m"
    "  `e[36msshls`e[0m`e[37m     list loaded SSH keys (ssh-add -l)`e[0m"
    ""

    "`e[35mNETWORK`e[0m"
    "  `e[36mips / myip`e[0m`e[37m    list local IPs / public IP`e[0m"
    "  `e[36mopenports`e[0m`e[37m     listening ports`e[0m"
    "  `e[36mping4`e[0m`e[37m         ping -Count 4`e[0m"
    "  `e[36mspeedtest`e[0m`e[37m     run a network speed test`e[0m"
    "  `e[36mflushdns`e[0m`e[37m      clear the DNS resolver cache`e[0m"
    "  `e[36mwh`e[0m`e[37m            whois`e[0m"
    "  `e[36mnginx-test / nginx-reload / nginx-restart`e[0m"
    ""

    "`e[35mSECURITY / CRYPTO`e[0m"
    "  `e[36msha256 / sha512`e[0m`e[37m   file checksums (Get-FileHash)`e[0m"
    "  `e[36mgpgls / gpglss / gpgenc / gpgdec / gpgsign / gpgverify`e[0m`e[37m   GPG`e[0m"
    ""

    "`e[35mRED TEAM`e[0m`e[37m (authorised testing only)`e[0m"
    "  `e[36mrevshell / listener`e[0m`e[37m    print a reverse shell one-liner / catch it`e[0m"
    "  `e[36mhydra-ssh / fuzz`e[0m`e[37m       brute-force SSH creds / ffuf directory fuzzing`e[0m"
    "  `e[36msubenum / msfq`e[0m`e[37m         subdomain enumeration / quiet msfconsole`e[0m"
    ""

    "`e[35mBLUE TEAM`e[0m"
    "  `e[36mauthfails / lastlogins`e[0m`e[37m  recent failed / successful logins`e[0m"
    "  `e[36mconns / fwstatus`e[0m`e[37m        established connections / firewall status`e[0m"
    "  `e[36msigcheck`e[0m`e[37m               verify a binary's Authenticode signature`e[0m"
    ""

    "`e[35mDATABASE`e[0m"
    "  `e[36mpgls / pgdump / pgrestore / pgsize / pgusers`e[0m`e[37m   PostgreSQL`e[0m"
    "  `e[36mmyls / mydump`e[0m`e[37m   MySQL`e[0m"
    "  `e[36mmconn / mdbs`e[0m`e[37m    MongoDB (mongosh)`e[0m"
    "  `e[36mrcli / rping / rkeys / rinfo / rmon / rflush`e[0m`e[37m   Redis`e[0m"
    "  `e[36msq / influx`e[0m`e[37m   SQLite / InfluxDB`e[0m"
    ""

    "`e[35mJSON`e[0m"
    "  `e[36mjqk / jqf / jqlen / json-keys / json-min`e[0m"
    "`e[37m  (pretty-print / raw output / length / keys / minify)`e[0m"
    ""

    "`e[35mFILE SYNC (rclone)`e[0m"
    "  `e[36mrclonecopy / rclonesync / rcloneremotes / rls`e[0m"
    ""

    "`e[35mEDITORS`e[0m"
    "  `e[36me / ec`e[0m`e[37m        code . / code (VS Code)`e[0m"
    "  `e[36mextinstall / extls / extrm`e[0m`e[37m   VS Code extension management`e[0m"
    "  `e[36mnvimconf`e[0m`e[37m      open nvim config in VS Code`e[0m"
    ""

    "`e[35mSHELL TOOLS`e[0m"
    "  `e[36mshck`e[0m`e[37m                          shellcheck on .sh files (sc reserved for sc.exe)`e[0m"
    "  `e[36mpsanalyse / psanalysefix`e[0m`e[37m      PSScriptAnalyzer lint / autofix`e[0m"
    "  `e[36msfmt`e[0m`e[37m                          shfmt format`e[0m"
    ""

    "`e[35mWINDOWS TERMINAL / TMUX (via WSL)`e[0m"
    "  `e[36mwt-here`e[0m`e[37m       open Windows Terminal in current directory`e[0m"
    "  `e[36mwt-split`e[0m`e[37m      split current pane`e[0m"
    "  `e[36mtn / tls / tk / tka`e[0m`e[37m   WSL tmux new/list/kill-session/kill-server`e[0m"
    "  `e[36mcluster`e[0m`e[37m       open all 4 cluster nodes in a tmux layout (WSL)`e[0m"
    ""

    "`e[35mGITHUB CLI`e[0m"
    "  `e[36mghclone / ghfork / ghrepo / ghwho`e[0m"
    "  `e[36mghprc / ghprl / ghprv / ghprs / ghprco / ghprm`e[0m`e[37m   pull requests`e[0m"
    "  `e[36mghissc / ghissl / ghissv / ghissclose`e[0m`e[37m   issues`e[0m"
    "  `e[36mghrun / ghwatch / ghfail`e[0m`e[37m   workflow runs`e[0m"
    "  `e[36mghrls / ghrlsc`e[0m`e[37m   releases   |   `e[0m`e[36mghgist / ghgistc`e[0m`e[37m   gists`e[0m"
    ""

    "`e[35mNVM`e[0m"
    "  `e[36mnvmuse / nvmls / nvmls-remote / nvminstall / nvmdefault / nvmlts`e[0m"
    ""

    "`e[35mPYTHON`e[0m"
    "  `e[36mpy / pip / venv / activate / ptest / plint / pfmt / preqs`e[0m"
    "  `e[36mdjr / djm / djmm / djs / djc`e[0m`e[37m   Django manage.py`e[0m"
    ""

    "`e[35mJAVASCRIPT / NODE / TYPESCRIPT`e[0m"
    "  `e[36mnpmi / nid / nr / nd / nb / ns / nt / nlint / nfmt`e[0m"
    "`e[37m  (npmi = npm install, ni is New-Item in PowerShell)`e[0m"
    ""

    "`e[35mRUBY / RAILS`e[0m"
    "  `e[36mrb / irb`e[0m`e[37m   ruby / interactive REPL`e[0m"
    "  `e[36mbe / binst / bcheck / bupd / bclean`e[0m`e[37m   Bundler`e[0m"
    "  `e[36mrspec / rspecf / rubocop / rubofix`e[0m`e[37m   testing and linting`e[0m"
    "  `e[36mrs / rc / rdm / rgen / rrout / rdreset`e[0m`e[37m   Rails server/console/migrate/generate/routes/db:reset`e[0m"
    "  `e[36mrbinstall / rbls / rbuse / rbglobal`e[0m`e[37m   rbenv`e[0m"
    ""

    "`e[35mPHP / LARAVEL`e[0m"
    "  `e[36mpa / par / pat / pserve`e[0m`e[37m   artisan / serve / tinker / built-in server`e[0m"
    "  `e[36mpam / pamm / pamc / pamr / pamfs / pads`e[0m`e[37m   migrations and seeding`e[0m"
    "  `e[36mparl / paq / paoc`e[0m`e[37m   routes / queue / clear caches`e[0m"
    "  `e[36mci / cupdate / creq / cdump / coutdated`e[0m`e[37m   Composer`e[0m"
    "  `e[36mpunit / pint`e[0m`e[37m   PHPUnit / Laravel Pint`e[0m"
    ""

    "`e[35mGO`e[0m"
    "  `e[36mgor / gob / got / gfmt / govet / gomod`e[0m"
    ""

    "`e[35mRUST`e[0m"
    "  `e[36mcr / cb / cbr / ct / ccheck / cfmt / cclean`e[0m"
    ""

    "`e[35mJAVA / BUILD TOOLS`e[0m"
    "  `e[36mmvnt / mvnb / mvni / mvnc / mvncb`e[0m`e[37m   Maven`e[0m"
    "  `e[36mgwb / gwt / gwr / gwc / gwcb`e[0m`e[37m        Gradle wrapper`e[0m"
    ""

    "`e[35mC / C++`e[0m"
    "  `e[36mcc2 / ccrun / ccdbg / ccsan`e[0m`e[37m   compile / compile+run / debug build / sanitizers (C)`e[0m"
    "  `e[36mcppc / cpprun / cppdbg / cppsan`e[0m`e[37m   same, for C++ (C++20)`e[0m"
    "  `e[36mcfmt2 / ctidy`e[0m`e[37m   clang-format / clang-tidy`e[0m"
    "  `e[36mhd / odump / symbols`e[0m`e[37m   binary inspection`e[0m"
    ""

    "`e[35mDOCKER`e[0m"
    "  `e[36mdps / dpa / dex / dlogs / dstop / drm / dimg / dprune`e[0m"
    "  `e[36mdcu / dcud / dcd / dcb / dcl`e[0m`e[37m   Docker Compose`e[0m"
    "  `e[36mdip`e[0m`e[37m                            print a container's IP address`e[0m"
    ""

    "`e[35mKUBERNETES`e[0m"
    "  `e[36mkc / kg / ka / kd / klogs / kns / kctx / kpods`e[0m"
    "  `e[36mkn`e[0m`e[37m                              switch the default namespace`e[0m"
    "  `e[36mkgpw`e[0m`e[37m                            watch pods live`e[0m"
    ""

    "`e[35mCLOUD`e[0m"
    "  `e[36mawsls / awswho / awsec2 / awslambda`e[0m`e[37m   AWS`e[0m"
    "  `e[36mazls / azwho / azgroup / azweb`e[0m`e[37m   Azure`e[0m"
    "  `e[36mgcwho / gcfg / gcvms / gcrun / gcbuild`e[0m`e[37m   GCP`e[0m"
    ""

    "`e[35mDEVOPS / IaC`e[0m"
    "  `e[36mtfi / tfp / tfa / tfaa / tfd / tfda / tff / tfv`e[0m`e[37m   Terraform`e[0m"
    "  `e[36mtfs / tfo / tfst / tfw / tfwn / tfwsel`e[0m`e[37m   Terraform state/workspace`e[0m"
    "  `e[36mhinst / hup / hupi / hrm / hls / hlsa / hsearch / hvals / hdiff`e[0m`e[37m   Helm`e[0m"
    "  `e[36mhrepo / hrepoadd / hrepoup`e[0m`e[37m   Helm repos`e[0m"
    "  `e[36mvup / vssh / vhalt / vreload / vdestroy / vstatus / vsnap`e[0m`e[37m   Vagrant`e[0m"
    "  `e[36maping / ai`e[0m`e[37m   Ansible ping / inventory`e[0m"
    ""

}

# cmds: list all custom functions with short descriptions.
# piped through less -RF (Git for Windows ships it) so real scrolling works on output this long
# and mouse-wheel scroll is handled by the pager itself instead of leaking through as arrow keys
# onto the prompt underneath. -R keeps the ANSI colours, -F quits straight away when the output
# fits one screen. LESSCHARSET=utf-8 so the box-drawing characters in the banner survive. Falls
# back to plain output when less is not on PATH; pressing q to leave less is a clean exit, not an
# error, so nothing is printed when the pager closes.
function cmds {
    $body = _cmdsBody
    $less = $null
    if (Get-Command less -ErrorAction SilentlyContinue) {
        $less = "less"
    } elseif (Test-Path "$env:ProgramFiles\Git\usr\bin\less.exe") {
        $less = "$env:ProgramFiles\Git\usr\bin\less.exe"
    }
    if ($less) {
        $env:LESSCHARSET = "utf-8"
        $body | & $less -RF
    } else {
        $body | Out-Host
    }
}

# _cachedInit: the path of a tool's saved init script, made by running the tool once and kept in
# ~/.cache/dotfiles. starting zoxide and starship on every new terminal costs more than the rest of
# the profile, so the script is only made again when the tool's executable is newer than it (after
# an upgrade) or than any file in DependsOn (a config the script bakes in). Transform edits the
# script before it is saved. the caller dot-sources the returned path so the init runs in the
# profile's own scope
function _cachedInit {
    param([string]$Name, [string]$Exe, [string[]]$InitArgs, [string[]]$DependsOn = @(), [scriptblock]$Transform)
    $dir = Join-Path $HOME '.cache/dotfiles'
    $file = Join-Path $dir "$Name-init.ps1"
    $sources = @($Exe) + @($DependsOn | Where-Object { Test-Path $_ })
    $newest = ($sources | ForEach-Object { (Get-Item $_).LastWriteTime } | Measure-Object -Maximum).Maximum
    if (-not (Test-Path $file) -or (Get-Item $file).LastWriteTime -lt $newest) {
        # Smart App Control can refuse to start an unsigned tool (zoxide from winget is one), which
        # is a terminating error that would print at the top of every new shell until it is allowed
        try { $script = & $Exe @InitArgs | Out-String } catch { return }
        # an empty result (the tool failed) is never saved, so the next start tries again
        if (-not $script.Trim()) { return }
        if ($Transform) { $script = & $Transform $script }
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
        Set-Content -Path $file -Value $script -Encoding utf8
    }
    $file
}
