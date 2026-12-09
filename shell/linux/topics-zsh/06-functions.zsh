# =============================================================================
# Shell functions
# Core functions available on every Linux machine regardless of which language
# tools are installed. Identical in purpose to the mac equivalents; zsh syntax
# is used throughout, the same as the mac zsh profile.
# =============================================================================

# mkcd: create a directory and cd into it in one step.
# uses 'command mkdir' to bypass the mkdir -pv alias and avoid duplicate flags.
mkcd() {
    command mkdir -p "$1" && cd "$1" || return
}

# welcome: the banner shown when a shell starts and after cls. plain text with labels so it
# reads the same in every terminal; normal (not bright) ansi colours because the high
# contrast palette makes the bright variants paler. DOTFILES_NO_BANNER=1 turns it off.
welcome() {
    [[ -n "$DOTFILES_NO_BANNER" ]] && return
    local rule="─────────────────────────────────────────────"
    echo -e ""
    echo -e "─ ${CYAN}${BOLD}Welcome back, Isaac${RESET} ───────────────────────"
    echo -e "  Machine   ${GREEN}$(hostname), $(. /etc/os-release 2>/dev/null; echo "${NAME:-Linux} ${VERSION_ID}")${RESET}"
    echo -e "  Shell     ${MAGENTA}zsh ${ZSH_VERSION}${RESET}"
    echo -e "  Session   ${YELLOW}$(date '+%a %d %b %Y, %H:%M')${RESET}"
    echo -e "${rule}"
    echo -e ""
}

# cls: hard-clear the terminal (including scrollback) and reprint the welcome banner.
# the \033[2J\033[3J\033[H sequence clears both the visible screen and the scrollback
# buffer - plain 'clear' only clears the visible area.
cls() {
    printf '\033[2J\033[3J\033[H'
    welcome
}

# sysinfo: the full system summary (os, cpu, gpu, memory, disk) on demand, kept out of the
# banner because it is slower than a new tab should be.
sysinfo() {
    if command -v fastfetch >/dev/null; then fastfetch; else echo "fastfetch is not installed: sudo apt install fastfetch (or sudo dnf install fastfetch)"; fi
}

# games: a menu of six terminal games (2048, Snake, Blocks, Meteors, Word, Typing test). arrows to choose,
# Enter to play, Q or Esc to leave any game.
games() {
    python3 "$DOTFILES/scripts/games.py" "$@"
}

# transcribe: speech in audio or video files to a .txt and an .srt beside each one, on this machine.
# transcribe --help lists the options.
transcribe() {
    python3 "$DOTFILES/scripts/transcribe.py" "$@"
}

# dot: pull the latest dotfiles and apply the Linux zsh profile.
dot() {
    # fall back to the standard clone path when DOTFILES is not set in this shell
    local dir="${DOTFILES:-$HOME/dev/github/repos/dotfiles/shell}"
    # DOTFILES is the shell folder inside the clone, so git is asked rather than looking for .git
    if ! git -C "$dir" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        echo -e "${RED}No dotfiles repo at $dir${RESET}"
        return 1
    fi
    echo -e "${CYAN}Pulling latest dotfiles...${RESET}"
    git -C "$dir" pull || return 1
    echo -e "${CYAN}Applying Linux zsh profile...${RESET}"
    # a linked ~/.zshrc already points at the repo copy. cp onto it fails as identical
    [[ -L ~/.zshrc ]] || cp "$dir/linux/zshrc" ~/.zshrc
    # linux/zshenv only turns off Ubuntu's slow global compinit, so an existing ~/.zshenv is left alone
    [[ -e ~/.zshenv ]] || ln -s "$dir/linux/zshenv" ~/.zshenv
    # shellcheck disable=SC1090
    source ~/.zshrc
    echo -e "${GREEN}Done - dotfiles are up to date${RESET}"
}


# listcmds: the live, raw counterpart to cmds() below. cmds() is a curated, hand-written
# cheat-sheet, this instead dumps every alias, function and PATH executable actually loaded
# right now, useful for checking what is really active rather than what the docs claim.
listcmds() {
    echo -e "${BOLD}${CYAN}=== Aliases ===${RESET}"
    alias
    echo ""
    echo -e "${BOLD}${CYAN}=== Functions ===${RESET}"
    # shellcheck disable=SC2296
    print -l ${(k)functions}
    echo ""
    echo -e "${BOLD}${CYAN}=== Executables in PATH (unique) ===${RESET}"
    # shellcheck disable=SC2296
    for d in ${(s/:/)PATH}; do
        ls -1 "$d" 2>/dev/null
    done | sort -u
    echo ""
    echo -e "${WHITE}Inspect a command's type: use 'whence -v <name>' or 'type -a <name>'${RESET}"
}
alias lc='listcmds'

# cmds: list all custom aliases and functions with short descriptions.
# piped through less so real scrolling works on output this long and mouse-wheel scroll is
# handled by less itself instead of leaking through as arrow keys onto the shell prompt
# underneath, the same mechanism git diff and man already use. Press q to exit.
cmds() {
    _cmds_body | less -RF
}
_cmds_body() {
    echo ""
    echo -e "${BOLD}${CYAN}=== Custom commands (type cmds to see this again, q to exit) ===${RESET}"
    echo -e "  ${MAGENTA}magenta = category${RESET}   ${CYAN}cyan = commands${RESET}   ${WHITE}white = descriptions${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}NAVIGATION${RESET}"
    echo -e "  ${CYAN}dev / downloads${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}GIT${RESET}"
    echo -e "  ${CYAN}gs / ga / gaa / gcmt / gpsh / gcp / gpul${RESET}   ${WHITE}status/add/commit/push/pull${RESET}"
    echo -e "  ${CYAN}glog / gco / gcb / gb / gd${RESET}           ${WHITE}log/checkout/branch/diff${RESET}"
    echo -e "  ${CYAN}gundo / gbd / gclean${RESET}                 ${WHITE}undo/delete branch/clean${RESET}"
    echo -e "  ${CYAN}gclean-branches${RESET}                      ${WHITE}delete every local branch already merged into main${RESET}"
    echo -e "  ${CYAN}automerge${RESET}                            ${WHITE}squash auto-merge the current PR and delete the branch${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}REPOS${RESET}"
    echo -e "  ${CYAN}pull-all${RESET}      ${WHITE}pull all repos in a directory${RESET}"
    echo -e "  ${CYAN}repo-status${RESET}   ${WHITE}show branch and clean/dirty state for every repo${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}SYSTEM${RESET}"
    echo -e "  ${CYAN}update${RESET}          ${WHITE}list everything out of date, then upgrade all after a yes${RESET}"
    echo -e "  ${CYAN}sysinfo${RESET}         ${WHITE}full system summary: os, cpu, gpu, memory, disk${RESET}"
    echo -e "  ${CYAN}copyout${RESET}         ${WHITE}run a command, show its output and copy all of it to the clipboard${RESET}"
    echo -e "  ${CYAN}logrun${RESET}          ${WHITE}run a command and save its output to ~/logs/<date>-<command>.log${RESET}"
    echo -e "  ${CYAN}games${RESET}           ${WHITE}six terminal games, from 2048 to Meteors (Q or Esc leaves)${RESET}"
    echo -e "  ${CYAN}transcribe${RESET}      ${WHITE}speech in audio or video to a .txt and .srt, on this machine${RESET}"
    echo -e "  ${CYAN}ll / la${RESET}         ${WHITE}ls -lah / ls -la${RESET}"
    echo -e "  ${CYAN}mkdir${RESET}           ${WHITE}mkdir -pv (creates parent dirs, verbose)${RESET}"
    echo -e "  ${CYAN}mkcd${RESET}            ${WHITE}mkdir + cd in one step${RESET}"
    echo -e "  ${CYAN}cls${RESET}             ${WHITE}hard-clear terminal (including scrollback) and reprint welcome banner${RESET}"
    echo -e "  ${CYAN}edit-profile${RESET}    ${WHITE}open ~/.zshrc in VS Code${RESET}"
    echo -e "  ${CYAN}reload-profile${RESET}  ${WHITE}hard-clear the terminal then source ~/.zshrc${RESET}"
    echo -e "  ${CYAN}dot${RESET}             ${WHITE}pull latest dotfiles and apply them${RESET}"
    echo -e "  ${CYAN}cmds${RESET}            ${WHITE}show this command reference (q to exit)${RESET}"
    echo -e "  ${CYAN}lc / listcmds${RESET}   ${WHITE}dump every alias, function and PATH executable actually loaded${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}UTILITIES${RESET}"
    echo -e "  ${CYAN}serve${RESET}         ${WHITE}python3 -m http.server 8080${RESET}"
    echo -e "  ${CYAN}pubip / myip${RESET}  ${WHITE}local public IP shortcuts${RESET}"
    echo -e "  ${CYAN}weather${RESET}       ${WHITE}terminal weather via wttr.in${RESET}"
    echo -e "  ${CYAN}duh${RESET}           ${WHITE}disk usage of current dir sorted by size${RESET}"
    echo -e "  ${CYAN}psgrep${RESET}        ${WHITE}ps aux | grep${RESET}"
    echo -e "  ${CYAN}battery${RESET}       ${WHITE}charge percentage and health${RESET}"
    echo -e "  ${CYAN}termtheme${RESET}     ${WHITE}every terminal on one theme, auto, default or follow zt${RESET}"
    echo -e "  ${CYAN}please${RESET}        ${WHITE}rerun the last command with sudo${RESET}"
    echo -e "  ${CYAN}cheat${RESET}         ${WHITE}instant command cheatsheet from cheat.sh${RESET}"
    echo -e "  ${CYAN}zipf${RESET}          ${WHITE}zip a file or folder into a same-named .zip${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}QUICK LAUNCHERS${RESET}"
    echo -e "  ${CYAN}google / gh-search / so / mdn${RESET}   ${WHITE}open a browser search on that site${RESET}"
    echo -e "  ${CYAN}npmjs / pypi / crates / godocs${RESET}  ${WHITE}jump to a package's page${RESET}"
    echo -e "  ${CYAN}packagist / rubygems / nugetpkg / hexpm${RESET} ${WHITE}jump to a package's page${RESET}"
    echo -e "  ${CYAN}mvnrepo / dockerhub${RESET}             ${WHITE}search a package registry${RESET}"
    echo -e "  ${CYAN}caniuse / regex101 / translate${RESET}  ${WHITE}open the tool directly${RESET}"
    echo -e "  ${CYAN}leetcode / neetcode / codeforces${RESET} ${WHITE}jump to a problem or profile${RESET}"
    echo -e "  ${CYAN}maps / yt / wiki${RESET}                ${WHITE}open a browser search on that site${RESET}"
    echo -e "  ${CYAN}vt / shodan / cve${RESET}               ${WHITE}security lookups${RESET}"
    echo -e "  ${CYAN}archive / bundlephobia${RESET}          ${WHITE}Wayback Machine / npm bundle size${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}COMMUNITY TOOLS${RESET}"
    echo -e "  ${CYAN}extract${RESET}           ${WHITE}unpack any archive (tar, zip, rar, 7z, gz, bz2...)${RESET}"
    echo -e "  ${CYAN}targz / gz${RESET}        ${WHITE}create .tar.gz / show compression ratio${RESET}"
    echo -e "  ${CYAN}dataurl${RESET}           ${WHITE}encode a file as a base64 data URL${RESET}"
    echo -e "  ${CYAN}envup${RESET}             ${WHITE}load a .env file into the current shell${RESET}"
    echo -e "  ${CYAN}digga${RESET}             ${WHITE}show all DNS records for a domain${RESET}"
    echo -e "  ${CYAN}dns-flush${RESET}         ${WHITE}flush the Linux DNS cache${RESET}"
    echo -e "  ${CYAN}clipcopy / paste${RESET}  ${WHITE}xclip (pipe to / read from clipboard)${RESET}"
    echo -e "  ${CYAN}change-extension${RESET}  ${WHITE}batch rename extensions (e.g. erb haml)${RESET}"
    echo -e "  ${CYAN}GET / POST / PUT / DELETE / HEAD${RESET}   ${WHITE}curl HTTP shortcuts${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}BREW (Linuxbrew)${RESET}"
    echo -e "  ${CYAN}bins / brm${RESET}                         ${WHITE}brew install / brew uninstall${RESET}"
    echo -e "  ${CYAN}bls / blsc${RESET}                         ${WHITE}brew list / brew list --cask${RESET}"
    echo -e "  ${CYAN}bsearch / binfo / bdr / brewclean${RESET}  ${WHITE}search/info/doctor/cleanup${RESET}"
    echo -e "  ${CYAN}bpin / bunpin / bdeps / bleave${RESET}      ${WHITE}pin/unpin/deps/autoremove${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}GLOBAL PIPE SHORTCUTS (zsh only)${RESET}"
    echo -e "  ${CYAN}G / H / T / L / N${RESET}   ${WHITE}| grep / head / tail / less / wc -l${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}SSH${RESET}"
    echo -e "  ${CYAN}node1-4${RESET}   ${WHITE}ssh node1/node2/node3/node4 (cluster shortcuts)${RESET}"
    echo -e "  ${CYAN}sshconf${RESET}   ${WHITE}open ~/.ssh/config in VS Code${RESET}"
    echo -e "  ${CYAN}sshls${RESET}     ${WHITE}list loaded SSH keys (ssh-add -l)${RESET}"
    echo -e "  ${CYAN}ssha${RESET}      ${WHITE}add a key to the agent every terminal shares (~/.ssh/agent.sock)${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}NETWORK${RESET}"
    echo -e "  ${CYAN}ips / myip${RESET}    ${WHITE}list local IPs / public IP${RESET}"
    echo -e "  ${CYAN}openports${RESET}     ${WHITE}netstat or lsof (listening ports)${RESET}"
    echo -e "  ${CYAN}ping4${RESET}         ${WHITE}ping -c 4${RESET}"
    echo -e "  ${CYAN}speedtest${RESET}     ${WHITE}run a network speed test${RESET}"
    echo -e "  ${CYAN}flushdns${RESET}      ${WHITE}clear the DNS resolver cache${RESET}"
    echo -e "  ${CYAN}tracepath / wh${RESET}   ${WHITE}traceroute / whois${RESET}"
    echo -e "  ${CYAN}nginx-test / nginx-reload / nginx-restart / nginx-log${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}SECURITY / CRYPTO${RESET}"
    echo -e "  ${CYAN}md5 / sha1 / sha256 / sha512${RESET}   ${WHITE}file checksums${RESET}"
    echo -e "  ${CYAN}gpgls / gpglss${RESET}    ${WHITE}list public / secret keys${RESET}"
    echo -e "  ${CYAN}gpgenc / gpgdec${RESET}   ${WHITE}encrypt / decrypt${RESET}"
    echo -e "  ${CYAN}gpgsign / gpgverify${RESET}   ${WHITE}sign / verify${RESET}"
    echo -e "  ${CYAN}gpgexport / gpgimport${RESET}   ${WHITE}export / import a key${RESET}"
    echo -e "  ${CYAN}nikto${RESET}         ${WHITE}web server vulnerability scanner${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}RED TEAM${RESET} ${WHITE}(authorised testing only)${RESET}"
    echo -e "  ${CYAN}revshell / listener${RESET}    ${WHITE}print a reverse shell one-liner / catch it${RESET}"
    echo -e "  ${CYAN}hydra-ssh / fuzz${RESET}       ${WHITE}brute-force SSH creds / ffuf directory fuzzing${RESET}"
    echo -e "  ${CYAN}subenum / msfq${RESET}         ${WHITE}subdomain enumeration / quiet msfconsole${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}BLUE TEAM${RESET}"
    echo -e "  ${CYAN}authfails / lastlogins${RESET}  ${WHITE}recent failed / successful logins${RESET}"
    echo -e "  ${CYAN}conns / fwstatus${RESET}        ${WHITE}established connections / firewall status${RESET}"
    echo -e "  ${CYAN}sigcheck${RESET}                ${WHITE}verify a binary's code signature${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}DATABASE${RESET}"
    echo -e "  ${CYAN}pgls / pgdump / pgrestore / pgsize / pgusers${RESET}   ${WHITE}PostgreSQL${RESET}"
    echo -e "  ${CYAN}myls / mydump${RESET}   ${WHITE}MySQL${RESET}"
    echo -e "  ${CYAN}mconn / mdbs${RESET}    ${WHITE}MongoDB (mongosh)${RESET}"
    echo -e "  ${CYAN}rcli / rping / rkeys / rinfo / rmon / rflush${RESET}   ${WHITE}Redis${RESET}"
    echo -e "  ${CYAN}sq / influx${RESET}   ${WHITE}SQLite / InfluxDB${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}JSON${RESET}"
    echo -e "  ${CYAN}jqk / jqf / jqlen / json-keys / json-min${RESET}"
    echo -e "  ${WHITE}(pretty-print / raw output / length / keys / minify)${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}FILE SYNC (rclone)${RESET}"
    echo -e "  ${CYAN}rclonecopy / rclonesync / rcloneremotes / rls${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}EDITORS${RESET}"
    echo -e "  ${CYAN}e / ec${RESET}        ${WHITE}code . / code (VS Code)${RESET}"
    echo -e "  ${CYAN}extinstall / extls / extrm${RESET}   ${WHITE}VS Code extension management${RESET}"
    echo -e "  ${CYAN}nvimconf${RESET}      ${WHITE}open nvim config in VS Code${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}SHELL TOOLS${RESET}"
    echo -e "  ${CYAN}sfmt / sfmtcheck / sfmtdiff${RESET}   ${WHITE}shfmt (format/check/diff shell scripts)${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}TMUX${RESET}"
    echo -e "  ${CYAN}tls / ts / tss / tw / tka / tconf / tlog${RESET}"
    echo -e "  ${WHITE}(list-sessions / split-v / split-h / new-window / kill-server / reload / capture)${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}GITHUB CLI${RESET}"
    echo -e "  ${CYAN}ghclone / ghfork / ghrepo / ghwho${RESET}"
    echo -e "  ${CYAN}ghprc / ghprl / ghprv / ghprs / ghprco / ghprm${RESET}   ${WHITE}pull requests${RESET}"
    echo -e "  ${CYAN}ghissc / ghissl / ghissv / ghissclose${RESET}   ${WHITE}issues${RESET}"
    echo -e "  ${CYAN}ghrun / ghwatch / ghfail${RESET}   ${WHITE}workflow runs${RESET}"
    echo -e "  ${CYAN}ghrls / ghrlsc${RESET}   ${WHITE}releases${RESET}   |   ${CYAN}ghgist / ghgistc${RESET}   ${WHITE}gists${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}NVM${RESET}"
    echo -e "  ${CYAN}nvmuse / nvmls / nvmls-remote / nvminstall / nvmdefault / nvmlts${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}PYTHON${RESET}"
    echo -e "  ${CYAN}py / pip / venv / activate / ptest / plint / pfmt / preqs${RESET}"
    echo -e "  ${CYAN}djr / djm / djmm / djs / djc${RESET}   ${WHITE}Django manage.py shortcuts${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}JAVASCRIPT / NODE / TYPESCRIPT${RESET}"
    echo -e "  ${CYAN}ni / nid / nr / nd / nb / ns / nt / nlint / nfmt${RESET}"
    echo -e "  ${WHITE}(install / install-dev / run / dev / build / start / test / lint / format)${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}RUBY / RAILS${RESET}"
    echo -e "  ${CYAN}rb / irb${RESET}   ${WHITE}ruby / interactive REPL${RESET}"
    echo -e "  ${CYAN}be / binst / bcheck / bupd / bclean${RESET}   ${WHITE}Bundler${RESET}"
    echo -e "  ${CYAN}rspec / rspecf / rubocop / rubofix${RESET}   ${WHITE}testing and linting${RESET}"
    echo -e "  ${CYAN}rs / rc / rdm / rgen / rrout${RESET}   ${WHITE}Rails server/console/migrate/generate/routes${RESET}"
    echo -e "  ${CYAN}rdc / rdd / rdreset / rds${RESET}   ${WHITE}Rails db:create/drop/reset/seed${RESET}"
    echo -e "  ${CYAN}rbinstall / rbls / rbuse / rbglobal${RESET}   ${WHITE}rbenv version management${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}PHP / LARAVEL${RESET}"
    echo -e "  ${CYAN}pa / par / pat / pserve${RESET}   ${WHITE}artisan / serve / tinker / built-in server${RESET}"
    echo -e "  ${CYAN}pam / pamm / pamc / pamr / pamfs / pads${RESET}   ${WHITE}migrations and seeding${RESET}"
    echo -e "  ${CYAN}parl / paq / paoc${RESET}   ${WHITE}routes / queue / clear caches${RESET}"
    echo -e "  ${CYAN}ci / cupdate / creq / cdump / coutdated${RESET}   ${WHITE}Composer${RESET}"
    echo -e "  ${CYAN}punit / pint${RESET}   ${WHITE}PHPUnit / Laravel Pint${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}GO${RESET}"
    echo -e "  ${CYAN}gor / gob / got / gfmt / govet / gomod${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}RUST${RESET}"
    echo -e "  ${CYAN}cr / cb / cbr / ct / ccheck / cfmt / cclean${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}JAVA / BUILD TOOLS${RESET}"
    echo -e "  ${CYAN}mvnt / mvnb / mvni / mvnc / mvncb${RESET}   ${WHITE}Maven${RESET}"
    echo -e "  ${CYAN}gwb / gwt / gwr / gwc / gwcb${RESET}        ${WHITE}Gradle wrapper${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}C / C++${RESET}"
    echo -e "  ${CYAN}cc2 / ccrun / ccdbg / ccsan${RESET}   ${WHITE}compile / compile+run / debug build / sanitizers (C)${RESET}"
    echo -e "  ${CYAN}cppc / cpprun / cppdbg / cppsan${RESET}   ${WHITE}same, for C++ (C++20)${RESET}"
    echo -e "  ${CYAN}cfmt2 / ctidy / dbg${RESET}   ${WHITE}clang-format / clang-tidy / gdb${RESET}"
    echo -e "  ${CYAN}bsize / hd / odump / symbols${RESET}   ${WHITE}binary inspection${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}DOCKER${RESET}"
    echo -e "  ${CYAN}dps / dpa / dex / dlogs / dstop / drm / dimg / dprune / docker-clean${RESET}"
    echo -e "  ${CYAN}dcu / dcud / dcd / dcb / dcl${RESET}   ${WHITE}Docker Compose${RESET}"
    echo -e "  ${CYAN}dip${RESET}                            ${WHITE}print a container's IP address${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}KUBERNETES${RESET}"
    echo -e "  ${CYAN}kc / kg / ka / kd / klogs / kns / kctx / kpods${RESET}"
    echo -e "  ${CYAN}kn${RESET}                              ${WHITE}switch the default namespace${RESET}"
    echo -e "  ${CYAN}kgpw${RESET}                            ${WHITE}watch pods live${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}CLOUD${RESET}"
    echo -e "  ${CYAN}awsls / awswho / awsec2 / awslambda${RESET}   ${WHITE}AWS${RESET}"
    echo -e "  ${CYAN}azls / azwho / azgroup / azweb${RESET}   ${WHITE}Azure${RESET}"
    echo -e "  ${CYAN}gcwho / gcfg / gcvms / gcrun / gcbuild${RESET}   ${WHITE}GCP${RESET}"
    echo ""

    echo -e "${BOLD}${MAGENTA}DEVOPS / IaC${RESET}"
    echo -e "  ${CYAN}tfi / tfp / tfa / tfaa / tfd / tfda / tff / tfv${RESET}   ${WHITE}Terraform plan/apply/destroy/fmt${RESET}"
    echo -e "  ${CYAN}tfs / tfo / tfst / tfw / tfwn / tfwsel${RESET}   ${WHITE}Terraform state/output/workspace${RESET}"
    echo -e "  ${CYAN}hinst / hup / hupi / hrm / hls / hlsa / hsearch / hvals / hdiff${RESET}   ${WHITE}Helm${RESET}"
    echo -e "  ${CYAN}hrepo / hrepoadd / hrepoup${RESET}   ${WHITE}Helm repos${RESET}"
    echo -e "  ${CYAN}vup / vssh / vhalt / vreload / vdestroy / vstatus / vsnap${RESET}   ${WHITE}Vagrant${RESET}"
    echo -e "  ${CYAN}aping / ai${RESET}   ${WHITE}Ansible ping / inventory${RESET}"
    echo ""

}
